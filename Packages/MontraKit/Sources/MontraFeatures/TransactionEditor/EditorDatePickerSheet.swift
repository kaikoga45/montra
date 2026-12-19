import MontraDesignSystem
import SwiftUI

// MARK: - EditorDatePickerSheet

/// Content-hugging date picker sheet [22]: Cancel / title / Done, native wheel DatePicker in a
/// surface card, and Today / Yesterday grouped buttons below.
struct EditorDatePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    @Binding var selection: Date

    @State private var workingDate: Date
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    private let calendar = Calendar.current
    private let topInset: CGFloat = 18

    init(title: String, selection: Binding<Date>) {
        self.title = title
        self._selection = selection
        self._workingDate = State(initialValue: selection.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: title,
                leadingTitle: "Cancel",
                trailingTitle: "Done",
                onLeading: { dismiss() },
                onTrailing: { commit() }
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
    }

    // MARK: - Content

    private var paddedContent: some View {
        VStack(spacing: MontraSpacing.md) {
            wheelsCard
            quickDatesRow
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.xs)
    }

    private var wheelsCard: some View {
        DatePicker("", selection: $workingDate, displayedComponents: .date)
            .datePickerStyle(.wheel)
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "en_US"))
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                    .fill(MontraColor.surface)
            )
            .clipShape(RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var quickDatesRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: MontraSpacing.sm) {
                quickButton("Today", date: Date())
                quickButton("Yesterday", date: yesterday)
            }
        } else {
            HStack(spacing: MontraSpacing.sm) {
                quickButton("Today", date: Date())
                quickButton("Yesterday", date: yesterday)
            }
        }
    }

    private func quickButton(_ label: String, date: Date) -> some View {
        let isSelected = calendar.isDate(workingDate, inSameDayAs: date)
        return Button {
            workingDate = date
        } label: {
            Text(label)
                .font(MontraFont.body)
                .foregroundColor(MontraColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                        .fill(MontraColor.surface)
                )
                .contentShape(RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var yesterday: Date {
        calendar.date(byAdding: .day, value: -1, to: Date()) ?? Date()
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + topInset + headerHeight + TxSheetMetrics.detentAdjustment
            : estimatedSheetHeight
    }

    private var estimatedSheetHeight: CGFloat {
        let base = topInset + TxSheetMetrics.headerHeight + TxSheetMetrics.detentAdjustment
        let quickRow: CGFloat = dynamicTypeSize.isAccessibilitySize ? (2 * 44 + 8) : 44
        return base + 4 + 216 + 16 + quickRow
    }

    // MARK: - Actions

    private func commit() {
        selection = workingDate
        dismiss()
    }
}
