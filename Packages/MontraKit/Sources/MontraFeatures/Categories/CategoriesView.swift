import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

/// Settings › Categories: searchable, filterable category management with rename, add and delete.
public struct CategoriesView: View {
    @EnvironmentObject private var store: MontraStore
    @State private var query = ""
    @State private var segment: CategoriesSegment = .all
    @State private var isEditing = false
    @State private var activeAlert: CategoriesAlert?
    @State private var textEntry: CategoriesTextEntryRequest?
    @StateObject private var dragState = CategoriesDragState()

    public init() {}

    // MARK: - Body

    public var body: some View {
        let counts = transactionCounts
        let tones = categoryTones
        let sections = makeSections(needle: folded(query))
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasMatches = sections.contains { !$0.categories.isEmpty }
        let showsNoResults = !trimmedQuery.isEmpty && !hasMatches

        VStack(spacing: 0) {
            controls
            content(
                sections: sections,
                counts: counts,
                tones: tones,
                showsNoResults: showsNoResults,
                trimmedQuery: trimmedQuery
            )
            footer
        }
        .background(MontraColor.background.ignoresSafeArea())
        .tint(MontraColor.accent)
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: toggleEditMode) {
                    Text(isEditing ? "Done" : "Edit")
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.accent)
                }
                .accessibilityLabel(isEditing ? "Done" : "Edit")
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .alert(alertTitle, isPresented: alertBinding) {
            alertActions
        } message: {
            alertMessage
        }
        .background(CategoriesTextEntryAlertHost(request: $textEntry))
        .onDisappear {
            dragState.endDrag()
        }
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search categories")
            MontraSegmentedControl(
                options: CategoriesSegment.allCases,
                title: { $0.title },
                selection: $segment
            )
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.sm)
    }

    // MARK: - List

    @ViewBuilder
    private func content(
        sections: [CategoriesSectionData],
        counts: [UUID: Int],
        tones: [UUID: PaletteTone],
        showsNoResults: Bool,
        trimmedQuery: String
    ) -> some View {
        if showsNoResults {
            noResultsContent(trimmedQuery: trimmedQuery)
        } else {
            sectionsContent(sections: sections, counts: counts, tones: tones)
        }
    }

    private func sectionsContent(
        sections: [CategoriesSectionData],
        counts: [UUID: Int],
        tones: [UUID: PaletteTone]
    ) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: MontraSpacing.md) {
                ForEach(sections) { section in
                    if !section.categories.isEmpty {
                        CategoriesSection(
                            kind: section.kind,
                            categories: section.categories,
                            transactionCounts: counts,
                            tones: tones,
                            isEditing: isEditing,
                            dragState: dragState,
                            onSelect: beginRename,
                            onDelete: requestDelete,
                            onMove: { draggedID, targetID in
                                moveCategory(id: draggedID, before: targetID)
                            }
                        )
                    }
                }
            }
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.md)
            .padding(.bottom, MontraSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.easeInOut(duration: 0.18), value: isEditing)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    /// No-results state centered in the available area below the controls.
    private func noResultsContent(trimmedQuery: String) -> some View {
        GeometryReader { proxy in
            ScrollView {
                MontraEmptyState(
                    icon: "magnifyingglass",
                    title: "No Results",
                    message: "No categories match \"\(trimmedQuery)\". Try a different search.",
                    buttonTitle: "Clear Search",
                    action: { clearSearch() }
                )
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .center)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var footer: some View {
        if !isEditing {
            VStack(spacing: MontraSpacing.md) {
                MontraPrimaryButton(title: "New Category", action: beginNewCategory)
                    .padding(.horizontal, MontraSpacing.md)

                Text("Categories in use can't be deleted — reassign their transactions first.")
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, MontraSpacing.md)
            }
            .padding(.bottom, MontraSpacing.lg + MontraSpacing.xs)
        }
    }

    // MARK: - Derived data

    private var transactionCounts: [UUID: Int] {
        var counts: [UUID: Int] = [:]
        for transaction in store.data.transactions {
            guard let categoryID = transaction.categoryID else { continue }
            counts[categoryID, default: 0] += 1
        }
        return counts
    }

    private var categoryTones: [UUID: PaletteTone] {
        let categories = store.data.categories
        var tones: [UUID: PaletteTone] = [:]
        tones.reserveCapacity(categories.count)
        for category in categories {
            tones[category.id] = CategoryPalette.tone(for: category, in: categories)
        }
        return tones
    }

    private func makeSections(needle: String) -> [CategoriesSectionData] {
        let allCategories = store.data.categories
        return segment.visibleKinds.map { kind in
            let matching = allCategories.filter { category in
                guard category.kind == kind else { return false }
                guard !needle.isEmpty else { return true }
                return folded(category.name).contains(needle)
            }
            return CategoriesSectionData(kind: kind, categories: matching)
        }
    }

    private func folded(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            )
    }

    // MARK: - Toolbar and state actions

    private func clearSearch() {
        query = ""
    }

    private func toggleEditMode() {
        if isEditing {
            dragState.endDrag()
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            isEditing.toggle()
        }
    }

    // MARK: - Category actions

    private func beginNewCategory() {
        let kind = segment.newCategoryKind
        textEntry = CategoriesTextEntryRequest(
            title: "New Category",
            message: nil,
            placeholder: "e.g. Groceries",
            initialText: "",
            onCommit: { name in
                commitNewCategory(name: name, kind: kind)
            }
        )
    }

    private func beginRename(_ category: MontraDomain.Category) {
        guard !category.isSystem else { return }
        textEntry = CategoriesTextEntryRequest(
            title: "Rename Category",
            message: "The new name applies everywhere this category appears.",
            placeholder: "Category Name",
            initialText: category.name,
            onCommit: { name in
                commitRename(category, name: name)
            }
        )
    }

    private func commitRename(_ category: MontraDomain.Category, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !category.isSystem else { return }
        do {
            try store.renameCategory(id: category.id, name: trimmed)
        } catch {
            presentError(error.localizedDescription)
        }
    }

    private func commitNewCategory(name: String, kind: CategoryKind) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            _ = try store.addCategory(name: trimmed, kind: kind)
        } catch {
            presentError(error.localizedDescription)
        }
    }

    private func requestDelete(_ category: MontraDomain.Category) {
        guard !category.isSystem else { return }
        let count = store.transactionCount(categoryID: category.id)
        guard count == 0 else {
            activeAlert = .inUse(category: category, count: count)
            return
        }
        do {
            try store.deleteCategory(id: category.id)
        } catch let error as MontraStoreError {
            if case .categoryInUse(let inUseCount) = error {
                activeAlert = .inUse(category: category, count: inUseCount)
            } else {
                presentError(error.localizedDescription)
            }
        } catch {
            presentError(error.localizedDescription)
        }
    }

    private func reassignAndDelete(_ category: MontraDomain.Category) {
        guard !category.isSystem else { return }
        store.reassignAndDeleteCategory(id: category.id)
    }

    private func moveCategory(id: UUID, before targetID: UUID?) {
        guard id != targetID else { return }
        do {
            try store.moveCategory(id: id, before: targetID)
        } catch {
            presentError(error.localizedDescription)
        }
    }

    /// Surfaces a store error after the current alert has finished dismissing.
    private func presentError(_ message: String) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            activeAlert = .error(message: message)
        }
    }

    // MARK: - Alert

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { activeAlert != nil },
            set: { isPresented in
                if !isPresented {
                    activeAlert = nil
                }
            }
        )
    }

    private var alertTitle: String {
        switch activeAlert {
        case .inUse:
            return "Category in Use"
        case .error:
            return "Couldn't Save Category"
        case .none:
            return ""
        }
    }

    @ViewBuilder
    private var alertActions: some View {
        switch activeAlert {
        case .inUse(let category, _):
            Button("Cancel", role: .cancel) {}
            Button("Reassign & Delete", role: .destructive) {
                reassignAndDelete(category)
            }

        case .error:
            Button("OK", role: .cancel) {}

        case .none:
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var alertMessage: some View {
        switch activeAlert {
        case .inUse(let category, let count):
            Text("\(category.name) has \(count) \(count == 1 ? "transaction" : "transactions"). Reassign them to Uncategorized before deleting this category.")

        case .error(let message):
            Text(message)

        case .none:
            EmptyView()
        }
    }

    // MARK: - Supporting types

    private struct CategoriesSectionData: Identifiable {
        let kind: CategoryKind
        let categories: [MontraDomain.Category]

        var id: CategoryKind { kind }
    }
}

// MARK: - Previews

#Preview("Categories") {
    NavigationStack {
        CategoriesView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
}

#Preview("Categories — Dark") {
    NavigationStack {
        CategoriesView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
    .preferredColorScheme(.dark)
}
