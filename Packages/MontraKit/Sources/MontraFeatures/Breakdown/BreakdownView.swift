import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - BreakdownView

/// Category breakdown pushed from Transactions: date-range summary with share bar and stats,
/// month-over-month insight, live category search and share-scaled category rows. Accepts
/// Month, Year, All Time, Last month, Last 3 months and custom ranges.
public struct BreakdownView: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let kind: CategoryKind

    @State private var selection: BreakdownDateSelection = .preset(.month)
    @State private var searchText = ""
    @State private var showingDateRangeSheet = false

    /// Creates a breakdown for the given kind (expense by default) over the current month.
    public init(kind: CategoryKind = .expense) {
        self.kind = kind
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                BreakdownSummaryCard(
                    kind: kind,
                    breakdown: fullBreakdown,
                    stats: stats,
                    range: resolvedRange,
                    dayCount: dayScopeRange.dayCount(calendar: calendar),
                    showsMonthComparison: showsMonthComparison,
                    currency: currency,
                    calendar: calendar,
                    onTapRange: { showingDateRangeSheet = true }
                )

                MontraSearchField(text: $searchText, placeholder: "Search categories")

                categoryCard

                if let insight = insightModel {
                    BreakdownInsightCard(model: insight)
                }
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, 12)
            .padding(.bottom, MontraSpacing.lg)
        }
        .background(MontraColor.background.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Breakdown")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showingDateRangeSheet) {
            BreakdownDateRangeSheet(selection: selection) { newSelection in
                selection = newSelection
            }
        }
    }

    // MARK: - Derived data

    private var data: AppData { store.data }
    private var currency: Currency { data.settings.currency }
    private var calendar: Calendar { Calendar.current }
    private var now: Date { Date() }
    private var trimmedSearch: String { TxFormat.trimmed(searchText) }

    /// Active inclusive range; `nil` for All Time (unbounded).
    private var resolvedRange: DateRange? {
        selection.range(containing: now, calendar: calendar)
    }

    /// Range used for day counts and stats. All Time uses the full-history range from the
    /// earliest activity through today; finite selections use their own range.
    private var dayScopeRange: DateRange {
        if let resolvedRange { return resolvedRange }
        return fullHistoryRange(now: now, calendar: calendar)
    }

    /// Full-history range ending today, anchored on the earliest transaction (falling back to
    /// the earliest profile creation date, then now) for All Time stats and avg/day.
    private func fullHistoryRange(now: Date, calendar: Calendar) -> DateRange {
        let earliestTransaction = data.transactions.map { $0.date }.min()
        let earliestProfile = data.profiles.map { $0.createdAt }.min()
        let earliest = earliestTransaction ?? earliestProfile ?? now
        let start = calendar.startOfDay(for: min(earliest, now))
        let end = PeriodCalculator.endOfDay(for: now, calendar: calendar)
        return DateRange(start: start, end: max(start, end))
    }

    /// Search filters only `rows`; total, topRows and allRows always describe the full range.
    /// All Time passes `nil` (unbounded) to the analytics.
    private var fullBreakdown: Breakdown {
        BreakdownAnalytics.breakdown(
            kind: kind,
            transactions: data.transactions,
            categories: data.categories,
            range: resolvedRange,
            searchText: searchText
        )
    }

    private var stats: BreakdownStats {
        let effectiveRange = dayScopeRange
        let days = max(1, effectiveRange.dayCount(calendar: calendar))
        switch kind {
        case .expense:
            let insights = BreakdownAnalytics.expenseInsights(
                transactions: data.transactions,
                categories: data.categories,
                range: effectiveRange,
                data: data,
                calendar: calendar
            )
            return BreakdownStats(
                averagePerDay: insights.averagePerDay,
                topCategory: insights.topCategory,
                previousMonthTotal: insights.previousMonthTotal,
                deltaFromPreviousMonth: insights.deltaFromPreviousMonth
            )
        case .income:
            let current = BreakdownAnalytics.breakdown(
                kind: .income,
                transactions: data.transactions,
                categories: data.categories,
                range: resolvedRange
            )
            let previousTotal: Decimal
            if showsMonthComparison {
                let previousRange = PeriodCalculator.previousMonthRange(
                    containing: effectiveRange.start,
                    calendar: calendar
                )
                previousTotal = BreakdownAnalytics.breakdown(
                    kind: .income,
                    transactions: data.transactions,
                    categories: data.categories,
                    range: previousRange
                ).total
            } else {
                previousTotal = 0
            }
            return BreakdownStats(
                averagePerDay: current.total / Decimal(days),
                topCategory: current.allRows.first,
                previousMonthTotal: previousTotal,
                deltaFromPreviousMonth: showsMonthComparison ? current.total - previousTotal : 0
            )
        }
    }

    /// Month-over-month comparison is only meaningful when the active range covers a single
    /// calendar month: the analytics compare the range total against the full calendar month
    /// before the range's start month. Month, Last month and single-month custom ranges qualify;
    /// Year, All Time, Last 3 months and multi-month custom ranges hide the comparison column
    /// and the insight card so a month label is never shown against a mismatched total.
    private var showsMonthComparison: Bool {
        switch selection {
        case .preset(.month), .preset(.lastMonth):
            return true
        case .preset(.year), .preset(.allTime), .preset(.last3Months):
            return false
        case .custom(let range):
            return isSingleCalendarMonth(range)
        }
    }

    private func isSingleCalendarMonth(_ range: DateRange) -> Bool {
        let start = calendar.dateComponents([.year, .month], from: range.start)
        let end = calendar.dateComponents([.year, .month], from: range.end)
        return start.year == end.year && start.month == end.month
    }

    private var insightModel: BreakdownInsightModel? {
        guard showsMonthComparison else { return nil }
        return BreakdownInsightModel.make(
            kind: kind,
            stats: stats,
            range: dayScopeRange,
            currency: currency,
            calendar: calendar
        )
    }

    // MARK: - By Category card

    private var categoryCard: some View {
        let breakdown = fullBreakdown
        let rows = breakdown.rows
        return MontraCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 2) {
                            categoryHeaderTitle
                            categoryHeaderCount(for: breakdown)
                        }
                    } else {
                        HStack(spacing: MontraSpacing.sm) {
                            categoryHeaderTitle
                            Spacer(minLength: MontraSpacing.sm)
                            categoryHeaderCount(for: breakdown)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .frame(minHeight: 36, alignment: .leading)

                if rows.isEmpty {
                    if trimmedSearch.isEmpty {
                        MontraCompactEmptyStateCard(
                            icon: "chart.pie",
                            title: kind == .expense ? "No Expenses" : "No Income",
                            message: "No \(kind.displayName.lowercased()) transactions in this date range.",
                            buttonTitle: "Show All Time"
                        ) {
                            selection = .preset(.allTime)
                        }
                        .padding(.bottom, MontraSpacing.xs)
                    } else {
                        MontraCompactEmptyStateCard(
                            message: "No categories match \"\(trimmedSearch)\". Try a different search."
                        ) {
                            searchText = ""
                        }
                        .padding(.bottom, MontraSpacing.xs)
                    }
                } else {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        BreakdownCategoryRow(row: row, kind: kind, currency: currency)
                        if index < rows.count - 1 {
                            TxRowSeparator()
                        }
                    }
                }
            }
        }
    }

    private var categoryHeaderTitle: some View {
        Text("BY CATEGORY")
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
    }

    private func categoryHeaderCount(for breakdown: Breakdown) -> some View {
        Text(countText(for: breakdown))
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
    }

    private func countText(for breakdown: Breakdown) -> String {
        let count = breakdown.rows.count
        if breakdown.filteredBySearch {
            return "\(count) \(count == 1 ? "result" : "results")"
        }
        return "\(count) \(count == 1 ? "category" : "categories")"
    }
}

// MARK: - Previews

#Preview("Breakdown") {
    NavigationStack {
        BreakdownView()
    }
    .environmentObject(MontraStore.preview())
}

#Preview("Breakdown — Income") {
    NavigationStack {
        BreakdownView(kind: .income)
    }
    .environmentObject(MontraStore.preview())
}
