import MontraDesignSystem
import MontraDomain
import SwiftUI

/// One category row: colored avatar, name, transaction count, and edit-mode delete and reorder affordances.
/// User categories stay tappable in edit mode (to rename); system categories are display-only.
struct CategoriesRow: View {
    /// Grouped two-line category row height from the design (`06 Categories`, `27 Edit Mode`).
    /// Also used for drop-position math.
    static let height: CGFloat = 67

    private static let leadingPadding: CGFloat = 14
    private static let trailingPadding: CGFloat = 14
    private static let editControlWidth: CGFloat = 44
    private static let contentSpacing: CGFloat = 8

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let category: MontraDomain.Category
    let transactionCount: Int
    let tone: PaletteTone
    let isEditing: Bool
    let isDragging: Bool
    let isDropTarget: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            if isEditing {
                leadingEditControl
            }

            if category.isSystem {
                rowContent
                    .accessibilityElement(children: .combine)
            } else {
                Button(action: onSelect) {
                    rowContent
                }
                .buttonStyle(CategoriesRowButtonStyle())
            }

            if isEditing && !category.isSystem {
                reorderHandle
                    .padding(.leading, Self.contentSpacing)
            }
        }
        .padding(.leading, isEditing ? 0 : Self.leadingPadding)
        .padding(.trailing, Self.trailingPadding)
        .frame(minHeight: Self.height)
        .background(isDropTarget ? MontraColor.accent.opacity(0.12) : Color.clear)
        .opacity(isDragging ? 0.5 : 1)
        .animation(.easeInOut(duration: 0.12), value: isDropTarget)
        .animation(.easeInOut(duration: 0.12), value: isDragging)
    }

    // MARK: - Edit controls

    /// Leading edit-mode control: a red outlined minus circle (44pt hit target) for user
    /// categories, or a same-width clear placeholder so system rows stay aligned.
    @ViewBuilder
    private var leadingEditControl: some View {
        if category.isSystem {
            Color.clear
                .frame(width: Self.editControlWidth, height: 44)
                .accessibilityHidden(true)
        } else {
            Button(action: onDelete) {
                Image(systemName: "minus.circle")
                    .font(.system(size: 22))
                    .foregroundColor(MontraColor.red)
                    .frame(width: Self.editControlWidth, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CategoriesRowButtonStyle())
            .accessibilityLabel("Delete \(category.name)")
        }
    }

    /// Reorder grip shown in edit mode on user categories; dragging the row starts a reorder.
    private var reorderHandle: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 17, weight: .medium))
            .foregroundColor(isDropTarget ? MontraColor.accent : MontraColor.tertiaryLabel)
            .frame(width: 18, height: 44)
            .accessibilityLabel("Reorder \(category.name)")
    }

    // MARK: - Content

    private var rowContent: some View {
        HStack(spacing: Self.contentSpacing) {
            ProfileAvatar(initial: category.name, tone: tone, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(category.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(textLineLimit)
                    .fixedSize(horizontal: false, vertical: true)

                Text(transactionCountText)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(textLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(1)

            Spacer(minLength: Self.contentSpacing)

            if !isEditing {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(MontraColor.tertiaryLabel)
                    .frame(width: 16, height: 16)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// Accessibility text sizes wrap titles and counts so rows grow vertically instead of
    /// truncating; default sizes keep the single-line metadata layout.
    private var textLineLimit: Int? {
        dynamicTypeSize.isAccessibilitySize ? nil : 1
    }

    private var transactionCountText: String {
        transactionCount == 1 ? "1 transaction" : "\(transactionCount) transactions"
    }
}

// MARK: - Button style

/// Press feedback for tappable row content and the edit-mode delete control.
private struct CategoriesRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
