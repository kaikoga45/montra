import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OnboardingProfilesMock

/// Miniature profile list shown on the first onboarding page.
struct OnboardingProfilesMock: View {
    private struct ProfileRow: Identifiable {
        let name: String
        let tone: PaletteTone
        let balance: Decimal

        var id: String { name }
    }

    private let rows: [ProfileRow] = [
        ProfileRow(name: "Personal", tone: .blue, balance: 32_450_500),
        ProfileRow(name: "Family", tone: .orange, balance: 9_860_000),
        ProfileRow(name: "Business", tone: .purple, balance: 5_980_000),
    ]

    var body: some View {
        VStack(spacing: MontraSpacing.sm) {
            ForEach(rows) { row in
                OnboardingMiniRowCard(
                    initial: row.name,
                    tone: row.tone,
                    title: row.name,
                    subtitle: CurrencyFormatter.format(row.balance, currency: .idr)
                )
            }
        }
        .padding(MontraSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
