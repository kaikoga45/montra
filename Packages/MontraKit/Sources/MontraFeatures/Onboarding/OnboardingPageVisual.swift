import MontraDesignSystem
import SwiftUI

// MARK: - OnboardingPageVisual

/// Large rounded illustration panel hosting the miniature mock UI for one onboarding page.
struct OnboardingPageVisual: View {
    let page: OnboardingPage

    var body: some View {
        ZStack {
            switch page {
            case .profiles:
                OnboardingProfilesMock()
            case .track:
                OnboardingTransactionsMock()
            case .charts:
                OnboardingWealthMock()
            case .backup:
                OnboardingBackupMock()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(MontraColor.fill)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        // The mock is passive artwork with a fixed measured composition; keep its lettering from scaling and truncating.
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(page.accessibilitySummary)
    }
}
