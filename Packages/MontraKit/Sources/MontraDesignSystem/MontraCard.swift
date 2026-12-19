import SwiftUI

// MARK: - MontraCard

/// Full-width grouped surface card with rounded corners and configurable inner padding.
public struct MontraCard<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    public init(padding: CGFloat = MontraSpacing.md, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                    .fill(MontraColor.surface)
            )
            .clipShape(RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous))
    }
}

// MARK: - Previews

#Preview("Card") {
    MontraPreviewContainer {
        MontraCard {
            VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                Text("Total Wealth · All Profiles")
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .textCase(.uppercase)
                Text("Rp48.290.500")
                    .font(MontraFont.title(.bold))
                    .foregroundColor(MontraColor.label)
            }
        }
        MontraCard(padding: MontraSpacing.sm) {
            Text("Compact card with 8pt padding")
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
        }
    }
}
