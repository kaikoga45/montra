import SwiftUI

// MARK: - MontraSecondaryButton

/// Full-width surface button with accent text, paired with primary actions.
public struct MontraSecondaryButton: View {
    private let title: String
    private let isEnabled: Bool
    private let action: () -> Void

    public init(title: String, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(MontraFont.body)
                .foregroundColor(isEnabled ? MontraColor.accent : MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, MontraSpacing.md)
                .padding(.vertical, MontraSpacing.sm)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                        .fill(MontraColor.surface)
                )
                .contentShape(RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous))
        }
        .buttonStyle(MontraPressableButtonStyle())
        .fixedSize(horizontal: false, vertical: true)
        .opacity(isEnabled ? 1 : 0.5)
        .disabled(!isEnabled)
    }
}

// MARK: - Previews

#Preview("Secondary Button") {
    MontraPreviewContainer {
        MontraSecondaryButton(title: "Restore from Backup…") {}
        MontraSecondaryButton(title: "Unavailable", isEnabled: false) {}
    }
}

#Preview("Secondary Button — Accessibility Large") {
    MontraPreviewContainer {
        MontraSecondaryButton(title: "Restore from Backup…") {}
        MontraSecondaryButton(title: "Unavailable", isEnabled: false) {}
    }
    .dynamicTypeSize(.accessibility2)
}
