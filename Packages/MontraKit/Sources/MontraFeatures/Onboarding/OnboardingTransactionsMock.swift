import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OnboardingTransactionsMock

/// Miniature transaction list shown on the second onboarding page.
struct OnboardingTransactionsMock: View {
    private struct TransactionRow: Identifiable {
        let title: String
        let initial: String
        let tone: PaletteTone
        let amount: Decimal

        var id: String { title }
    }

    private let rows: [TransactionRow] = [
        TransactionRow(
            title: "Salary · Personal",
            initial: "S",
            tone: .green,
            amount: 6_800_000
        ),
        TransactionRow(
            title: "Transfer to Family",
            initial: "T",
            tone: .blue,
            amount: -500_000
        ),
        TransactionRow(
            title: "Groceries · Personal",
            initial: "G",
            tone: .orange,
            amount: -84_200
        ),
    ]

    var body: some View {
        VStack(spacing: MontraSpacing.sm) {
            ForEach(rows) { row in
                OnboardingMiniRowCard(
                    initial: row.initial,
                    tone: row.tone,
                    title: row.title,
                    subtitle: CurrencyFormatter.signed(row.amount, currency: .idr)
                )
            }
        }
        .padding(MontraSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
