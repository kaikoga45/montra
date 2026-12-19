import SwiftUI

// MARK: - MontraTextButton

/// Full-width inline text action with a 44pt minimum height and an optional custom color for destructive actions.
public struct MontraTextButton: View {
    private let title: String
    private let isEnabled: Bool
    private let color: Color
    private let action: () -> Void

    public init(
        title: String,
        isEnabled: Bool = true,
        color: Color = MontraColor.accent,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isEnabled = isEnabled
        self.color = color
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(MontraFont.body)
                .foregroundColor(color)
                .opacity(isEnabled ? 1 : 0.4)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, MontraSpacing.md)
                .padding(.vertical, MontraSpacing.xs)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(MontraPressableButtonStyle())
        .fixedSize(horizontal: false, vertical: true)
        .disabled(!isEnabled)
    }
}

// MARK: - Previews

#Preview("Text Button") {
    MontraPreviewContainer {
        MontraTextButton(title: "Clear All Filters") {}
        MontraTextButton(title: "Delete Transaction", color: MontraColor.red) {}
        MontraTextButton(title: "Unavailable Action", isEnabled: false) {}
    }
}

#Preview("Text Button — Accessibility Large") {
    MontraPreviewContainer {
        MontraTextButton(title: "Clear All Filters") {}
        MontraTextButton(title: "Delete Transaction", color: MontraColor.red) {}
        MontraTextButton(title: "Unavailable Action", isEnabled: false) {}
    }
    .dynamicTypeSize(.accessibility2)
}
