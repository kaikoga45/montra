import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OverviewStatCard

/// Half-width cash-flow card for period income or expenses.
/// `amount` is signed: positive income renders as `+Rp…`, negative expenses render as `-Rp…`.
/// Matches the reference `176.5×75` card: radius 16, padding 14, plain 14pt arrow glyph +
/// Footnote 13 regular secondary label, Title 22 regular label value.
struct OverviewStatCard: View {
    enum Kind {
        case income
        case expense
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let kind: Kind
    let amount: Decimal
    let currency: Currency

    var body: some View {
        MontraCard(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: symbolName)
                        .font(.system(size: 14))
                        .foregroundColor(tint)
                        .accessibilityHidden(true)

                    Text(title)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(CurrencyFormatter.signed(amount, currency: currency))
                    .font(MontraFont.title)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.5 : 0.6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(CurrencyFormatter.signed(amount, currency: currency))")
    }

    private var title: String {
        switch kind {
        case .income: return "Income"
        case .expense: return "Expenses"
        }
    }

    private var symbolName: String {
        switch kind {
        case .income: return "arrow.down.left"
        case .expense: return "arrow.up.right"
        }
    }

    private var tint: Color {
        switch kind {
        case .income: return MontraColor.green
        case .expense: return MontraColor.red
        }
    }
}

// MARK: - Previews

#Preview("Stat Cards") {
    HStack(alignment: .top, spacing: MontraSpacing.sm) {
        OverviewStatCard(kind: .income, amount: 6_800_000, currency: .idr)
        OverviewStatCard(kind: .expense, amount: -2_140_000, currency: .idr)
    }
    .padding(MontraSpacing.md)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .background(MontraColor.background.ignoresSafeArea())
}
