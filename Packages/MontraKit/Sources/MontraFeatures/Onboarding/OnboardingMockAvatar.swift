import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OnboardingMockAvatar

/// Miniature 36pt avatar used inside the onboarding illustration cards.
struct OnboardingMockAvatar: View {
    let initial: String
    let tone: PaletteTone

    var body: some View {
        ZStack {
            Circle()
                .fill(MontraColor.color(for: tone))
            Text(displayInitial)
                // Measured mock glyph: 16pt regular avatar initial (`418433413:4850`).
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(MontraColor.onAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }

    private var displayInitial: String {
        guard let first = initial.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "?" }
        return String(first).uppercased()
    }
}
