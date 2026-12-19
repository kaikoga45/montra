import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - BreakdownSummaryCard

/// Breakdown summary card [59]: date-range pill with calendar icon, day count, signed total
/// (LargeTitle 34 regular, kind color), 12pt stacked share bar, divider and three stats
/// (Avg / day, Top category, vs previous month for single-month scopes).
struct BreakdownSummaryCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let kind: CategoryKind
    let breakdown: Breakdown
    let stats: BreakdownStats
    let range: DateRange?
    let dayCount: Int
    /// True only for single-calendar-month ranges (Month, Last month, single-month custom),
    /// where the month-over-month comparison label and analytics share the same anchor.
    let showsMonthComparison: Bool
    let currency: Currency
    let calendar: Calendar
    let onTapRange: () -> Void

    private var tint: Color {
        kind == .expense ? MontraColor.red : MontraColor.green
    }

    private var rangeLabel: String {
        guard let range else { return "All Time" }
        return TxFormat.dateRangePill(range, calendar: calendar)
    }

    var body: some View {
        MontraCard(padding: MontraSpacing.md) {
            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                topRow

                Text(TxFormat.signedTotal(breakdown.total, kind: kind, currency: currency))
                    .font(MontraFont.largeTitle)
                    .foregroundColor(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .accessibilityLabel(
                        "Total \(CurrencyFormatter.format(breakdown.total, currency: currency))"
                    )

                BreakdownShareBar(rows: breakdown.allRows)

                TxRowSeparator()

                statsRow
            }
        }
    }

    // MARK: - Top row

    @ViewBuilder
    private var topRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                rangePill
                dayCountLabel
            }
        } else {
            HStack(alignment: .center, spacing: MontraSpacing.sm) {
                rangePill
                Spacer(minLength: MontraSpacing.sm)
                dayCountLabel
            }
        }
    }

    private var rangePill: some View {
        Button(action: onTapRange) {
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.system(size: 13))
                    .foregroundColor(MontraColor.secondaryLabel)
                    .frame(width: 14, height: 14)
                Text(rangeLabel)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(MontraColor.secondaryLabel)
                    .frame(width: 14, height: 14)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 8 : 0)
            .frame(minHeight: 28)
            .background(Capsule(style: .continuous).fill(MontraColor.fill))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Date range, \(rangeLabel)")
        .accessibilityHint("Change the date range")
    }

    private var dayCountLabel: some View {
        Text("\(dayCount) \(dayCount == 1 ? "day" : "days")")
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
            .lineLimit(1)
    }

    // MARK: - Stats

    @ViewBuilder
    private var statsRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                statColumns
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .top, spacing: MontraSpacing.sm) {
                statColumns
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var statColumns: some View {
        statColumn(
            title: "Avg / day",
            value: CurrencyFormatter.format(stats.averagePerDay, currency: currency),
            color: MontraColor.label
        )
        statColumn(
            title: "Top category",
            value: topCategoryText,
            color: MontraColor.label
        )
        if showsMonthComparison {
            statColumn(
                title: "vs \(previousMonthName)",
                value: deltaValueText,
                color: deltaColor
            )
        }
    }

    private func statColumn(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
            Text(value)
                .font(MontraFont.subhead)
                .foregroundColor(color)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var topCategoryText: String {
        guard let top = stats.topCategory else { return "—" }
        let percent = Int((min(max(top.share, 0), 1) * 100).rounded())
        return "\(top.name) \(percent)%"
    }

    private var previousMonthName: String {
        let anchor = range?.start ?? Date()
        let previousDate = calendar.date(byAdding: .month, value: -1, to: anchor) ?? anchor
        return TxFormat.monthName(previousDate)
    }

    private var deltaValueText: String {
        CurrencyFormatter.signed(stats.deltaFromPreviousMonth, currency: currency)
    }

    private var deltaColor: Color {
        let delta = stats.deltaFromPreviousMonth
        if delta == 0 { return MontraColor.secondaryLabel }
        switch kind {
        case .expense:
            return delta < 0 ? MontraColor.green : MontraColor.red
        case .income:
            return delta > 0 ? MontraColor.green : MontraColor.red
        }
    }
}
