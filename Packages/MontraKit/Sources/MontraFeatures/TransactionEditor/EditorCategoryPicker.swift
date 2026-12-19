import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - EditorCategoryPicker

/// Content-hugging single-select category picker [20] for one kind with a trailing `+` action
/// for creating a category inline. Tapping a row selects it and dismisses immediately.
struct EditorCategoryPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var store: MontraStore
    let kind: CategoryKind
    @Binding private var selectedID: UUID?

    @State private var query = ""
    @State private var showingNewCategory = false
    @State private var newCategoryName = ""
    @State private var errorMessage: String?
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    private let topInset: CGFloat = 29

    init(kind: CategoryKind, selectedID: Binding<UUID?>) {
        self.kind = kind
        self._selectedID = selectedID
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: "Category",
                leadingTitle: "Cancel",
                onLeading: { dismiss() }
            )
            .overlay(alignment: .topTrailing) {
                Button {
                    newCategoryName = ""
                    errorMessage = nil
                    showingNewCategory = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(MontraColor.label, MontraColor.fill)
                        .font(.system(size: 36))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 12)
                .accessibilityLabel("Add")
            }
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
        .alert("New Category", isPresented: $showingNewCategory) {
            TextField("Category name", text: $newCategoryName)
            Button("Cancel", role: .cancel) {
                newCategoryName = ""
            }
            Button("Save") {
                createCategory()
            }
            .disabled(TxFormat.trimmed(newCategoryName).isEmpty)
        } message: {
            Text("Add a new \(kind.displayName.lowercased()) category. It will be selected for this transaction.")
        }
    }

    // MARK: - Content

    private var paddedContent: some View {
        let categories = filteredCategories
        let allCategories = store.data.categories
        return VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search categories")

            if let errorMessage {
                Text(errorMessage)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if categories.isEmpty {
                emptyState
            } else {
                MontraSectionLabel(kind == .expense ? "Expense" : "Income")
                MontraCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                            row(category: category, allCategories: allCategories)
                            if index < categories.count - 1 {
                                TxRowSeparator()
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.md)
    }

    private var isEmptyList: Bool {
        filteredCategories.isEmpty
    }

    private var filteredCategories: [MontraDomain.Category] {
        let categories = store.data.categories.filter { $0.kind == kind }
        guard !TxFormat.trimmed(query).isEmpty else { return categories }
        return categories.filter { TxSearch.matches(query: query, in: $0.name) }
    }

    private func row(category: MontraDomain.Category, allCategories: [MontraDomain.Category]) -> some View {
        let isSelected = selectedID == category.id
        let tone = CategoryPalette.tone(for: category, in: allCategories)
        return Button {
            selectedID = category.id
            dismiss()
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
        .accessibilityLabel(Text("\(category.name), \(kind.displayName) category"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    @ViewBuilder
    private var emptyState: some View {
        let trimmedQuery = TxFormat.trimmed(query)
        if trimmedQuery.isEmpty {
            MontraCompactEmptyStateCard(
                icon: "square.grid.2x2",
                title: "No Categories",
                message: "No \(kind.displayName.lowercased()) categories yet.",
                buttonTitle: "New Category"
            ) {
                newCategoryName = ""
                errorMessage = nil
                showingNewCategory = true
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
        let count = filteredCategories.count
        guard count > 0 else {
            let compactCard: CGFloat = dynamicTypeSize.isAccessibilitySize ? 286 : 198
            return base + 16 + 36 + 16 + compactCard
        }
        let card = CGFloat(count) * 64 + CGFloat(max(count - 1, 0))
        return base + 16 + 36 + 16 + 15.67 + 16 + card
    }

    // MARK: - Actions

    private func createCategory() {
        let trimmed = TxFormat.trimmed(newCategoryName)
        guard !trimmed.isEmpty else {
            errorMessage = MontraStoreError.emptyName.localizedDescription
            return
        }
        do {
            let category = try store.addCategory(name: trimmed, kind: kind)
            newCategoryName = ""
            errorMessage = nil
            selectedID = category.id
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
