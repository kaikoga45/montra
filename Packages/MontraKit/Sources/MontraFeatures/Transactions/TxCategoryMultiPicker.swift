import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - TxCategoryMultiPicker

/// Searchable multi-select category picker [55] used by the filter sheet. Grouped white cards
/// per kind with 64pt avatar rows; none ticked means all categories; Done commits, Cancel reverts.
struct TxCategoryMultiPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var store: MontraStore
    @Binding private var selection: Set<UUID>

    @State private var working: Set<UUID>
    @State private var query = ""
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    private let topInset: CGFloat = 18

    init(selection: Binding<Set<UUID>>) {
        self._selection = selection
        self._working = State(initialValue: selection.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: "Categories",
                leadingTitle: "Cancel",
                trailingTitle: "Done",
                onLeading: { dismiss() },
                onTrailing: {
                    selection = working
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
        .txSheetNaturalHeight { paddedContent.id(isEmptyList) }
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
        let matches = matches(categories: store.data.categories)
        return VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search categories")

            if matches.isEmpty {
                emptyState
            } else {
                let expense = matches.filter { $0.kind == .expense }
                let income = matches.filter { $0.kind == .income }
                if !expense.isEmpty {
                    categorySection(title: "Expense", categories: expense)
                }
                if !income.isEmpty {
                    categorySection(title: "Income", categories: income)
                }
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.xs)
    }

    private func categorySection(title: String, categories: [MontraDomain.Category]) -> some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSectionLabel(title)
            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                        row(category)
                        if index < categories.count - 1 {
                            TxRowSeparator()
                        }
                    }
                }
            }
        }
    }

    private func row(_ category: MontraDomain.Category) -> some View {
        let isSelected = working.contains(category.id)
        let tone = CategoryPalette.tone(for: category, in: store.data.categories)
        return Button {
            toggle(category.id)
        } label: {
            HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: MontraSpacing.sm) {
                ProfileAvatar(initial: category.name, tone: tone, size: 36)

                Text(category.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)

                Spacer(minLength: MontraSpacing.sm)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(MontraColor.accent)
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 0)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(category.name), \(category.kind.displayName) category"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    @ViewBuilder
    private var emptyState: some View {
        let trimmedQuery = TxFormat.trimmed(query)
        if trimmedQuery.isEmpty {
            MontraCompactEmptyStateCard(
                icon: "square.grid.2x2",
                title: "No Categories",
                message: "There are no categories to filter by yet.",
                buttonTitle: "Close"
            ) {
                dismiss()
            }
        } else {
            MontraCompactEmptyStateCard(
                message: "No categories match \"\(trimmedQuery)\". Try a different search."
            ) {
                query = ""
            }
        }
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + topInset + headerHeight + TxSheetMetrics.detentAdjustment
            : estimatedSheetHeight
    }

    private var estimatedSheetHeight: CGFloat {
        let base = topInset + TxSheetMetrics.headerHeight + TxSheetMetrics.detentAdjustment
        let matches = matches(categories: store.data.categories)
        guard !matches.isEmpty else {
            let compactCard: CGFloat = dynamicTypeSize.isAccessibilitySize ? 286 : 198
            return base + 4 + 36 + 16 + compactCard
        }
        let counts = [
            matches.filter { $0.kind == .expense }.count,
            matches.filter { $0.kind == .income }.count,
        ].filter { $0 > 0 }
        var content: CGFloat = 4 + 36
        for count in counts {
            let card = CGFloat(count) * 64 + CGFloat(max(count - 1, 0))
            content += 16 + 15.67 + 16 + card
        }
        return base + content
    }

    // MARK: - Helpers

    private var isEmptyList: Bool {
        matches(categories: store.data.categories).isEmpty
    }

    private func matches(categories: [MontraDomain.Category]) -> [MontraDomain.Category] {
        guard !TxFormat.trimmed(query).isEmpty else { return categories }
        return categories.filter { TxSearch.matches(query: query, in: $0.name) }
    }

    private func toggle(_ id: UUID) {
        if working.contains(id) {
            working.remove(id)
        } else {
            working.insert(id)
        }
    }
}
