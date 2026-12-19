import SwiftUI

// MARK: - MontraEmptyState

/// Centered empty and no-results block with an icon badge, title, message and optional surface action button.
public struct MontraEmptyState: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let icon: String
    private let title: String
    private let message: String
    private let buttonTitle: String?
    private let action: (() -> Void)?

    public init(
        icon: String = "magnifyingglass",
        title: String = "No Results",
        message: String,
        buttonTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.buttonTitle = buttonTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: MontraSpacing.md) {
            ZStack {
                Circle()
                    .fill(MontraColor.fill)
                Image(systemName: icon)
                    .font(.system(size: 30))
                    .foregroundColor(MontraColor.secondaryLabel)
            }
            .frame(width: 72, height: 72)
            .accessibilityHidden(true)

            Text(title)
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .multilineTextAlignment(.center)

            Text(message)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let buttonTitle, !buttonTitle.isEmpty, let action {
                Button(action: action) {
                    emptyStateButtonLabel(buttonTitle)
                }
                .buttonStyle(MontraPressableButtonStyle())
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, MontraSpacing.md)
        .padding(.vertical, MontraSpacing.lg)
    }

    // MARK: Button label

    private func emptyStateButtonText(_ title: String) -> some View {
        Text(title)
            .font(MontraFont.body)
            .foregroundColor(MontraColor.accent)
            .multilineTextAlignment(.center)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MontraSpacing.md)
            .padding(.vertical, MontraSpacing.sm)
    }

    @ViewBuilder
    private func emptyStateButtonFrame(_ title: String) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            emptyStateButtonText(title)
                .frame(maxWidth: .infinity, minHeight: 50)
        } else {
            emptyStateButtonText(title)
                .frame(minHeight: 50)
        }
    }

    private func emptyStateButtonLabel(_ title: String) -> some View {
        emptyStateButtonFrame(title)
            .background(
                RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                    .fill(MontraColor.surface)
            )
            .contentShape(RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous))
    }
}

// MARK: - Previews

#Preview("Empty State") {
    MontraPreviewContainer {
        MontraEmptyState(
            message: "No transactions match \"xyzqq\". Try a different search, or clear the search and filters to see everything.",
            buttonTitle: "Clear Search"
        ) {}
        MontraEmptyState(
            icon: "tray",
            title: "No Transactions Yet",
            message: "Add your first transaction to start tracking your wealth."
        )
    }
}

#Preview("Empty State — Accessibility Large") {
    MontraPreviewContainer {
        MontraEmptyState(
            message: "No transactions match \"xyzqq\". Try a different search, or clear the search and filters to see everything.",
            buttonTitle: "Clear Search"
        ) {}
    }
    .dynamicTypeSize(.accessibility2)
}
