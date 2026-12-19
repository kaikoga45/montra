import MontraDesignSystem
import SwiftUI

// MARK: - OnboardingPageContent

/// Page layout for the carousel: illustration panel, centered title and supporting copy.
struct OnboardingPageContent: View {
    let page: OnboardingPage

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // At accessibility text sizes the page can grow past the pager; let it scroll instead of clipping.
                ScrollView {
                    pageContent
                }
            } else {
                pageContent
            }
        }
    }

    /// At accessibility sizes the illustration yields some height so enlarged copy fits above the page control.
    private var panelHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 270 : 330
    }

    private var pageContent: some View {
        VStack(spacing: MontraSpacing.md) {
            OnboardingPageVisual(page: page)
                .frame(height: panelHeight)

            Text(page.title)
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(page.subtitle)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .contain)
    }
}
