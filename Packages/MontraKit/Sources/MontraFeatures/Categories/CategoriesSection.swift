import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI
import UniformTypeIdentifiers

/// Section header and grouped surface card for one category kind, including edit-mode reorder targets.
struct CategoriesSection: View {
    let kind: CategoryKind
    let categories: [MontraDomain.Category]
    let transactionCounts: [UUID: Int]
    let tones: [UUID: PaletteTone]
    let isEditing: Bool
    @ObservedObject var dragState: CategoriesDragState
    let onSelect: (MontraDomain.Category) -> Void
    let onDelete: (MontraDomain.Category) -> Void
    let onMove: (UUID, UUID?) -> Void

    /// Runtime-measured row heights so drag insertion halves stay accurate when Dynamic Type
    /// grows a row beyond its default minimum height.
    @State private var rowHeights: [UUID: CGFloat] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSectionLabel(text: headerTitle)

            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(categories) { category in
                        row(for: category)
                        if category.id != categories.last?.id || showsTrailingDropZone {
                            separator
                        }
                    }
                    if showsTrailingDropZone {
                        trailingDropZone
                            .onDrop(
                                of: [.plainText],
                                delegate: CategoriesDropDelegate(
                                    target: .trailing(kind),
                                    kind: kind,
                                    dragState: dragState,
                                    onPerformDrop: { draggedID, _ in
                                        handleTrailingDrop(draggedID: draggedID)
                                    }
                                )
                            )
                    }
                }
            }
        }
        .onPreferenceChange(CategoriesRowHeightKey.self) { heights in
            if rowHeights != heights {
                rowHeights = heights
            }
        }
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(for category: MontraDomain.Category) -> some View {
        let baseRow = CategoriesRow(
            category: category,
            transactionCount: transactionCounts[category.id] ?? 0,
            tone: tones[category.id] ?? CategoryPalette.tone(for: category),
            isEditing: isEditing,
            isDragging: isEditing && dragState.draggingID == category.id,
            isDropTarget: isEditing && dragState.dropTarget == .row(category.id),
            onSelect: { onSelect(category) },
            onDelete: { onDelete(category) }
        )

        if isEditing && !category.isSystem {
            baseRow
                .background(rowHeightReader(for: category.id))
                .onDrag {
                    dragState.beginDrag(id: category.id, kind: kind)
                    return NSItemProvider(object: category.id.uuidString as NSString)
                }
                .onDrop(
                    of: [.plainText],
                    delegate: CategoriesDropDelegate(
                        target: .row(category.id),
                        kind: kind,
                        dragState: dragState,
                        onPerformDrop: { draggedID, location in
                            handleRowDrop(on: category, draggedID: draggedID, location: location)
                        }
                    )
                )
        } else {
            baseRow
        }
    }

    private func rowHeightReader(for id: UUID) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: CategoriesRowHeightKey.self,
                value: [id: proxy.size.height]
            )
        }
    }

    // MARK: - Trailing drop zone

    /// Appears only while a category of this kind is being dragged, so the resting edit-mode
    /// layout matches the reference and the user still has an explicit drop target for the end.
    private var showsTrailingDropZone: Bool {
        isEditing
            && dragState.draggingKind == kind
            && categories.contains { !$0.isSystem }
    }

    private var trailingDropZone: some View {
        let isTargeted = dragState.dropTarget == .trailing(kind)
        return HStack(spacing: MontraSpacing.xs) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 12, weight: .semibold))
                .accessibilityHidden(true)
            Text("Drop to Move to End")
                .font(MontraFont.footnote)
        }
        .foregroundColor(isTargeted ? MontraColor.accent : MontraColor.secondaryLabel)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 44)
        .background(isTargeted ? MontraColor.accent.opacity(0.12) : Color.clear)
        .contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.12), value: isTargeted)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Drop handling

    /// Applies a drop on a user row. The lower half inserts after the target (before the next user
    /// category, or at the end when the target is last); the upper half inserts before the target.
    private func handleRowDrop(
        on target: MontraDomain.Category,
        draggedID: UUID,
        location: CGPoint
    ) {
        defer { dragState.endDrag() }
        guard isEditing, !target.isSystem else { return }

        let reorderable = categories.filter { !$0.isSystem }
        guard reorderable.contains(where: { $0.id == draggedID }),
              let targetIndex = reorderable.firstIndex(where: { $0.id == target.id }) else {
            return
        }

        let rowHeight = rowHeights[target.id] ?? CategoriesRow.height
        let resolvedTargetID: UUID?
        if location.y > rowHeight / 2 {
            let nextIndex = targetIndex + 1
            resolvedTargetID = nextIndex < reorderable.count ? reorderable[nextIndex].id : nil
        } else {
            resolvedTargetID = target.id
        }

        guard resolvedTargetID != draggedID else { return }
        onMove(draggedID, resolvedTargetID)
    }

    /// Applies a drop on the trailing zone: moves the dragged user category to the end.
    private func handleTrailingDrop(draggedID: UUID) {
        defer { dragState.endDrag() }
        guard isEditing else { return }

        let reorderable = categories.filter { !$0.isSystem }
        guard reorderable.contains(where: { $0.id == draggedID }) else { return }
        onMove(draggedID, nil)
    }

    // MARK: - Chrome

    private var headerTitle: String {
        kind == .expense ? "EXPENSES" : "INCOME"
    }

    /// Full-bleed 1pt separator inside the grouped card.
    private var separator: some View {
        Rectangle()
            .fill(MontraColor.separator)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Row height preference

/// Collects each reorderable row's measured height for drop-position math.
private struct CategoriesRowHeightKey: PreferenceKey {
    static var defaultValue: [UUID: CGFloat] = [:]

    static func reduce(value: inout [UUID: CGFloat], nextValue: () -> [UUID: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
