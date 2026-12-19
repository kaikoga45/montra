import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - TxSummaryStripCard

/// All-mode summary strip: `Income | Expenses | Net` for the currently filtered scope.
/// 56pt tall surface card with three equal columns, 14pt horizontal and 10pt vertical insets,
/// footnote labels in sentence case and regular subhead values. Transfers are excluded.
struct TxSummaryStripCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let income: Decimal
    let expenses: Decimal
    let currency: Currency

    private var net: Decimal { income - expenses }

    var body: some View {
        MontraCard(padding: 0) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    // Accessibility text sizes: stack the three columns so labels and values
                    // never collide or truncate.
                    VStack(alignment: .leading, spacing: 10) {
                        column(title: "Income", value: incomeText, color: MontraColor.green)
                        column(title: "Expenses", value: expensesText, color: MontraColor.red)
                        column(title: "Net", value: netText, color: MontraColor.label)
                    }
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        column(title: "Income", value: incomeText, color: MontraColor.green)
                        column(title: "Expenses", value: expensesText, color: MontraColor.red)
                        column(title: "Net", value: netText, color: MontraColor.label)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 56, alignment: .top)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("Income \(incomeText), Expenses \(expensesText), Net \(netText)")
        )
    }

    // MARK: - Values

    private var incomeText: String {
        CurrencyFormatter.signed(income, currency: currency)
    }

    private var expensesText: String {
        CurrencyFormatter.signed(-expenses, currency: currency)
    }

    private var netText: String {
        CurrencyFormatter.signed(net, currency: currency)
    }

    // MARK: - Columns

    private func column(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value)
                .font(MontraFont.subhead)
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.55 : 0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
