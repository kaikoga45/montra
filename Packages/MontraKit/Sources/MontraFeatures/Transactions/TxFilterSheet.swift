import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - TxFilterRoute

private enum TxFilterRoute: String, Identifiable {
    case profiles
    case categories
    case dateRange

    var id: String { rawValue }
}

// MARK: - TxFilterSheet

/// Filter sheet [17]: grouped PROFILE, CATEGORY, single-select DATE card
/// (Month / Year / All Time / Custom range…), TYPE segmented control and a grouped
/// Clear All Filters action. Edits a local draft; Done commits, Cancel reverts.
struct TxFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: MontraStore
    @Binding private var filters: TxFilters

    @State private var draft: TxFilters
    @State private var route: TxFilterRoute?
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    private let now: Date
    private let calendar: Calendar
    private let topInset: CGFloat = 18

    init(filters: Binding<TxFilters>) {
        self._filters = filters
        self._draft = State(initialValue: filters.wrappedValue)
        self.now = Date()
        self.calendar = Calendar.current
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: "Filter",
                leadingTitle: "Cancel",
                trailingTitle: "Done",
                trailingEnabled: true,
                onLeading: { dismiss() },
                onTrailing: {
                    filters = draft
                    dismiss()
                }
            )
            .txSheetHeaderHeight()
            .padding(.top, topInset)

            ScrollView {
                paddedContent
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .txSheetNaturalHeight { paddedContent }
        .onPreferenceChange(TxSheetHeightKey.self) { height in
            contentHeight = height
        }
        .onPreferenceChange(TxSheetHeaderHeightKey.self) { height in
            headerHeight = height
        }
        .background(TxSheetDetentController(height: sheetHeight).frame(width: 1, height: 1))
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .onAppear {
            let qaArgs = ProcessInfo.processInfo.arguments
            if qaArgs.contains("-qaCustomFilter") {
                if let month = PeriodCalculator.range(for: .month, containing: now, calendar: calendar) {
                    draft.dateFilter = .custom(month)
                }
            }
            if qaArgs.contains("-qaOpenDateRange") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { route = .dateRange }
            }
            if qaArgs.contains("-qaFilterProfiles") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { route = .profiles }
            }
            if qaArgs.contains("-qaFilterCategories") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { route = .categories }
            }
        }
        .sheet(item: $route) { route in
            switch route {
            case .profiles:
                TxProfileMultiPicker(selection: $draft.profileIDs)
            case .categories:
                TxCategoryMultiPicker(selection: $draft.categoryIDs)
            case .dateRange:
                BreakdownDateRangeSheet(
                    selection: BreakdownDateSelection(dateFilter: draft.dateFilter),
                    now: now,
                    calendar: calendar
                ) { selection in
                    draft.dateFilter = selection.transactionDateFilter(
                        containing: now,
                        calendar: calendar
                    )
                }
            }
        }
    }

    // MARK: - Content

    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            profileSection
            categorySection
            dateSection
            typeSection
            clearAllSection
        }
    }

    private var paddedContent: some View {
        sheetContent
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.xs)
        }

    // MARK: - Sections

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Profile")
            MontraCard(padding: 0) {
                EditorFormRow(
                    title: "Profiles",
                    value: draft.profileSummary(profiles: store.data.profiles)
                ) {
                    route = .profiles
                }
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Category")
            MontraCard(padding: 0) {
                EditorFormRow(
                    title: "Categories",
                    value: draft.categorySummary(categories: store.data.categories)
                ) {
                    route = .categories
                }
            }
        }
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Date")
            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    dateRow(.month)
                    rowDivider
                    dateRow(.year)
                    rowDivider
                    dateRow(.allTime)
                    rowDivider
                    customDateRow
                }
            }
        }
    }

    private var typeSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Type")
            MontraSegmentedControl(
                options: TxListMode.allCases,
                title: { $0.title },
                selection: $draft.mode
            )
        }
    }

    private var clearAllSection: some View {
        MontraCard(padding: 0) {
            Button {
                draft = TxFilters()
            } label: {
                Text("Clear All Filters")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.accent)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear All Filters")
        }
    }

    // MARK: - Date rows

    private func dateRow(_ preset: DateRangePreset) -> some View {
        TxSelectableRow(
            title: preset.title,
            detail: preset.subtitle(containing: now, calendar: calendar),
            isSelected: draft.dateFilter == filter(for: preset)
        ) {
            draft.dateFilter = filter(for: preset)
        }
    }

    private var customDateRow: some View {
        let isCustom = isCustomDateFilter
        let detail = customRangeText ?? "Set dates"
        return TxSelectableRow(
            title: "Custom range…",
            detail: detail,
            isSelected: isCustom,
            showsDisclosure: !isCustom
        ) {
            route = .dateRange
        }
    }

    private var isCustomDateFilter: Bool {
        if case .custom = draft.dateFilter { return true }
        return false
    }

    private var customRangeText: String? {
        guard case .custom(let range) = draft.dateFilter else { return nil }
        return TxFormat.dateRangePill(range, calendar: calendar)
    }

    private var rowDivider: some View {
        TxRowSeparator()
    }

    private func filter(for preset: DateRangePreset) -> TransactionDateFilter {
        switch preset {
        case .month:
            return .month
        case .year:
            return .year
        case .allTime:
            return .allTime
        case .lastMonth, .last3Months:
            guard let range = preset.range(containing: now, calendar: calendar) else {
                return .allTime
            }
            return .custom(range)
        }
    }

    // MARK: - Sheet height

    private var sheetHeight: CGFloat {
        // Hidden mirror reports the natural padded content height; until its first report use
        // the default-state height so the sheet opens at its final visual size.
        contentHeight > 0
            ? contentHeight + topInset + headerHeight + TxSheetMetrics.detentAdjustment
            : 601.17
    }
}
