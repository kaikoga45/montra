import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OnboardingMiniRowCard

/// White 63pt rounded card with an avatar and two lines of text used in the Profiles and Track mocks.
struct OnboardingMiniRowCard: View {
    let initial: String
    let tone: PaletteTone
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: MontraSpacing.sm) {
            OnboardingMockAvatar(initial: initial, tone: tone)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 63)
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                .fill(MontraColor.surface)
        )
    }
}
