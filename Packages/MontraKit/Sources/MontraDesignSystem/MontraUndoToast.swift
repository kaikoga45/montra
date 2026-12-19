import SwiftUI

// MARK: - MontraUndoToast

/// Full-width dark toast bar with a single accent action, used for Undo after a delete.
/// At accessibility Dynamic Type sizes the message and Undo action stack vertically.
public struct MontraUndoToast: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let text: String
    private let actionTitle: String
    private let action: () -> Void

    public init(text: String, actionTitle: String = "Undo", action: @escaping () -> Void) {
        self.text = text
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                .fill(MontraColor.label)
        )
    }

    // MARK: Layouts

    /// Default 46pt toast row.
    private var standardLayout: some View {
        HStack(spacing: MontraSpacing.sm) {
            Text(text)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.background)
                .lineLimit(1)

            Spacer(minLength: MontraSpacing.sm)

            undoButton
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 46)
    }

    /// Accessibility layout: wrapping message above the trailing Undo action.
    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.xs) {
            Text(text)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.background)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                undoButton
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, MontraSpacing.sm)
        .frame(maxWidth: .infinity)
    }

    private var undoButton: some View {
        Button(action: action) {
            Text(actionTitle)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.accent)
                .lineLimit(1)
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(MontraPressableButtonStyle())
    }
}

// MARK: - Previews

#Preview("Undo Toast") {
    MontraPreviewContainer {
        MontraUndoToast(text: "Transaction deleted") {}
    }
}

#Preview("Undo Toast — Accessibility Large") {
    MontraPreviewContainer {
        MontraUndoToast(text: "Transaction deleted") {}
    }
    .dynamicTypeSize(.accessibility2)
}
