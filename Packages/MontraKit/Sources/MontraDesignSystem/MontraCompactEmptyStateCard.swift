import SwiftUI

// MARK: - MontraCompactEmptyStateCard

/// Compact surface no-results card for sheets: 48pt Fill icon circle, Subhead title, Footnote message
/// and a 36pt Fill action button, with 10pt gaps and 24pt/16pt vertical/horizontal padding.
/// At accessibility Dynamic Type sizes the button grows and fills the card width.
public struct MontraCompactEmptyStateCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let icon: String
    private let title: String
    private let message: String
    private let buttonTitle: String
    private let action: () -> Void

    public init(
        icon: String = "magnifyingglass",
        title: String = "No Results",
        message: String,
        buttonTitle: String = "Clear Search",
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.buttonTitle = buttonTitle
        self.action = action
    }

    public var body: some View {
        MontraCard(padding: 0) {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(MontraColor.fill)
                    Image(systemName: icon)
                        .font(.system(size: 22))
                        .foregroundColor(MontraColor.secondaryLabel)
                        .frame(width: 22, height: 22)
                }
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)

                VStack(spacing: 10) {
                    Text(title)
                        .font(MontraFont.subhead)
                        .foregroundColor(MontraColor.label)
                        .multilineTextAlignment(.center)

                    Text(message)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)

                Button(action: action) {
                    compactEmptyButtonLabel(buttonTitle)
                }
                .buttonStyle(MontraPressableButtonStyle())
                .padding(.vertical, -4)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, MontraSpacing.lg)
            .padding(.horizontal, MontraSpacing.md)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Button label

    private func compactEmptyButtonText(_ title: String) -> some View {
        Text(title)
            .font(MontraFont.subhead)
            .foregroundColor(MontraColor.accent)
            .multilineTextAlignment(.center)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MontraSpacing.md)
            .padding(.vertical, MontraSpacing.sm)
    }

    @ViewBuilder
    private func compactEmptyButtonFrame(_ title: String) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            compactEmptyButtonText(title)
                .frame(maxWidth: .infinity, minHeight: 36)
        } else {
            compactEmptyButtonText(title)
                .frame(minHeight: 36)
        }
    }

    private func compactEmptyButtonLabel(_ title: String) -> some View {
        compactEmptyButtonFrame(title)
            .background(
                RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                    .fill(MontraColor.fill)
            )
            // 44pt tall hit area around the visual button.
            .padding(.vertical, 4)
            .contentShape(Rectangle())
    }
}

// MARK: - Previews

#Preview("Compact Empty State Card") {
    MontraPreviewContainer {
        MontraCompactEmptyStateCard(
            message: "No profiles match \"xyzqq\". Try a different search."
        ) {}
        MontraCompactEmptyStateCard(
            icon: "doc.text.magnifyingglass",
            message: "No categories match \"xyzqq\". Try a different search or clear the search."
        ) {}
    }
}

#Preview("Compact Empty State Card — Accessibility Large") {
    MontraPreviewContainer {
        MontraCompactEmptyStateCard(
            message: "No profiles match \"xyzqq\". Try a different search."
        ) {}
    }
    .dynamicTypeSize(.accessibility2)
}
