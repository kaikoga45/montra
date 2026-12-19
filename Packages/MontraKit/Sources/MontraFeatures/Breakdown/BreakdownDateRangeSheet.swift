import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - BreakdownDateField

private enum BreakdownDateField: String, Identifiable {
    case from
    case to

    var id: String { rawValue }

    var title: String {
        switch self {
        case .from: return "From"
        case .to: return "To"
        }
    }
}

// MARK: - BreakdownDateRangeSheet

/// Shared single-select Date Range sheet [63/79]: fixed period presets plus a Custom range row
/// that reveals From / To rows opening the wheel date picker. Edits a local draft; Done applies
/// the selection, Cancel reverts.
struct BreakdownDateRangeSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let now: Date
    private let calendar: Calendar
    private let onApply: (BreakdownDateSelection) -> Void
    private let topInset: CGFloat = 29

    @State private var draft: BreakdownDateSelection
    @State private var dateField: BreakdownDateField?
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    init(
        selection: BreakdownDateSelection,
        now: Date = Date(),
        calendar: Calendar = .current,
        onApply: @escaping (BreakdownDateSelection) -> Void
    ) {
        self.now = now
        self.calendar = calendar
        self.onApply = onApply
        self._draft = State(initialValue: selection)
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: "Date Range",
                leadingTitle: "Cancel",
                trailingTitle: "Done",
                onLeading: { dismiss() },
                onTrailing: {
                    onApply(draft)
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
        .txSheetNaturalHeight { paddedContent.id(isCustom) }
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
            if ProcessInfo.processInfo.arguments.contains("-qaSelectCustomAfter") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { selectCustom() }
            }
        }
        .sheet(item: $dateField) { field in
            EditorDatePickerSheet(
                title: field.title,
                selection: customDateBinding(for: field)
            )
        }
    }

    // MARK: - Content

    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            presetSection
            if case .custom(let range) = draft {
                customRangeSection(range)
            }
        }
    }

    private var paddedContent: some View {
        sheetContent
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.md)
        }

    // MARK: - Sections

    private var presetSection: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Date Range")
            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(DateRangePreset.allCases) { preset in
                        presetRow(preset)
                        rowDivider
                    }
                    customRow
                }
            }
        }
    }

    private func customRangeSection(_ range: DateRange) -> some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            MontraSectionLabel("Custom Range")
            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    EditorFormRow(title: "From", value: TxFormat.fullDate(range.start)) {
                        dateField = .from
                    }
                    rowDivider
                    EditorFormRow(title: "To", value: TxFormat.fullDate(range.end)) {
                        dateField = .to
                    }
                }
            }
        }
    }

    private var rowDivider: some View {
        TxRowSeparator()
    }

    // MARK: - Rows

    private func presetRow(_ preset: DateRangePreset) -> some View {
        TxSelectableRow(
            title: preset.title,
            detail: preset.subtitle(containing: now, calendar: calendar),
            isSelected: isSelected(preset)
        ) {
            select(preset)
        }
    }

    private var customRow: some View {
        let isCustomSelected = isCustom
        let detail = currentCustomRange.map { TxFormat.dateRangePill($0, calendar: calendar) } ?? "Set dates"
        return TxSelectableRow(
            title: "Custom range…",
            detail: detail,
            isSelected: isCustomSelected,
            showsDisclosure: !isCustomSelected
        ) {
            selectCustom()
        }
    }

    // MARK: - Draft state

    private var isCustom: Bool {
        if case .custom = draft { return true }
        return false
    }

    private var currentCustomRange: DateRange? {
        if case .custom(let range) = draft { return range }
        return nil
    }

    private func isSelected(_ preset: DateRangePreset) -> Bool {
        if case .preset(let selected) = draft { return selected == preset }
        return false
    }

    private var sheetHeight: CGFloat {
        // Hidden mirror reports the natural padded content height for the current draft
        // (fixed presets or the expanded Custom range); until its first report use a
        // selection-aware estimate so the sheet opens at its final visual size.
        contentHeight > 0
            ? contentHeight + topInset + headerHeight + TxSheetMetrics.detentAdjustment
            : estimatedSheetHeight
    }

    /// Initial presentation estimate matching the metadata row heights so SwiftUI's initial
    /// `.height` detent is already the content-hugging height before the first frame.
    private var estimatedSheetHeight: CGFloat {
        let base = topInset + TxSheetMetrics.headerHeight + TxSheetMetrics.detentAdjustment
        let labelHeight: CGFloat = 15.67
        let presetCard: CGFloat = 6 * 49 + 5 * 1
        let presetSection: CGFloat = labelHeight + 8 + presetCard
        let customSection: CGFloat = labelHeight + 8 + (2 * 49 + 1)
        var content: CGFloat = 16 + presetSection
        if isCustom {
            content += 16 + customSection
        }
        return base + content
    }

    // MARK: - Actions

    private func select(_ preset: DateRangePreset) {
        draft = .preset(preset)
    }

    private func selectCustom() {
        guard !isCustom else { return }
        let seeded = draft.range(containing: now, calendar: calendar)
            ?? PeriodCalculator.range(for: .month, containing: now, calendar: calendar)
            ?? DateRange(
                start: calendar.startOfDay(for: now),
                end: PeriodCalculator.endOfDay(for: now, calendar: calendar)
            )
        draft = .custom(seeded)
    }

    private func customDateBinding(for field: BreakdownDateField) -> Binding<Date> {
        Binding(
            get: {
                guard case .custom(let range) = draft else { return Date() }
                return field == .from ? range.start : range.end
            },
            set: { newValue in
                setCustomDate(newValue, field: field)
            }
        )
    }

    /// Updates the custom range's From / To while keeping start ≤ end and day bounds inclusive.
    private func setCustomDate(_ date: Date, field: BreakdownDateField) {
        let current: DateRange
        if case .custom(let range) = draft {
            current = range
        } else {
            selectCustom()
            guard case .custom(let seeded) = draft else { return }
            current = seeded
        }

        switch field {
        case .from:
            let newStart = calendar.startOfDay(for: date)
            if newStart > current.end {
                draft = .custom(
                    DateRange(
                        start: newStart,
                        end: PeriodCalculator.endOfDay(for: date, calendar: calendar)
                    )
                )
            } else {
                draft = .custom(DateRange(start: newStart, end: current.end))
            }
        case .to:
            let newEnd = PeriodCalculator.endOfDay(for: date, calendar: calendar)
            if newEnd < current.start {
                draft = .custom(
                    DateRange(
                        start: calendar.startOfDay(for: date),
                        end: newEnd
                    )
                )
            } else {
                draft = .custom(DateRange(start: current.start, end: newEnd))
            }
        }
    }
}
