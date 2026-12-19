import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - TxCategoryCard

/// Compact category card shown in Expense or Income mode [53, 62]: Footnote uppercase header
/// with a colored Body total, top three categories plus an aggregated Other row as
/// name / bar / amount lines, a divider and a `View All Categories` link into Breakdown.
struct TxCategoryCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let kind: CategoryKind
    let breakdown: Breakdown
    let currency: Currency

    private var tint: Color {
        kind == .expense ? MontraColor.red : MontraColor.green
    }

    private var headerTitle: String {
        kind == .expense ? "EXPENSES BY CATEGORY" : "INCOME BY CATEGORY"
    }

    var body: some View {
        MontraCard(padding: 0) {
            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                header

                if breakdown.topRows.isEmpty {
                    Text(emptyCopy)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                } else {
                    ForEach(Array(breakdown.topRows.enumerated()), id: \.offset) { _, row in
                        barRow(row)
                    }
                }

                Rectangle()
                    .fill(MontraColor.separator)
                    .frame(height: 1)

                TxPushLink(value: .breakdown(kind), accessibilityLabel: "View All Categories") {
                    HStack(spacing: MontraSpacing.sm) {
                        Text("View All Categories")
                            .font(MontraFont.body)
                            .foregroundColor(MontraColor.accent)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(MontraColor.secondaryLabel)
                            .frame(width: 16, height: 16)
                    }
                    .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 6 : 0)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
        }
    }

    // MARK: - Header

    @ViewBuilder
    private var header: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                headerLabel
                headerTotal
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: MontraSpacing.sm) {
                headerLabel
                Spacer(minLength: 8)
                headerTotal
            }
            .frame(minHeight: 21)
            .accessibilityElement(children: .combine)
        }
    }

    private var headerLabel: some View {
        Text(headerTitle)
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.75)
            .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
    }

    private var headerTotal: some View {
        Text(TxFormat.signedTotal(breakdown.total, kind: kind, currency: currency))
            .font(MontraFont.body)
            .foregroundColor(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    // MARK: - Category bar row

    @ViewBuilder
    private func barRow(_ row: BreakdownRow) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: MontraSpacing.sm) {
                    Text(row.name)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: MontraSpacing.sm)
                    Text(TxFormat.signedAmount(for: row, kind: kind, currency: currency))
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                }
                progressBar(row)
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack(spacing: MontraSpacing.sm) {
                Text(row.name)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 64, alignment: .leading)

                progressBar(row)

                Text(TxFormat.signedAmount(for: row, kind: kind, currency: currency))
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.trailing)
            }
            .frame(height: 16)
            .accessibilityElement(children: .combine)
        }
    }

    private func progressBar(_ row: BreakdownRow) -> some View {
        let color = barColor(for: row)
        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(MontraColor.fill)
                Capsule(style: .continuous)
                    .fill(color)
                    .frame(width: barWidth(share: row.share, totalWidth: geometry.size.width))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    private func barColor(for row: BreakdownRow) -> Color {
        row.name == "Other" ? MontraColor.tertiaryLabel : MontraColor.color(for: row.tone)
    }

    private func barWidth(share: Double, totalWidth: CGFloat) -> CGFloat {
        let clamped = min(max(share, 0), 1)
        guard clamped > 0, totalWidth > 0 else { return 0 }
        return max(4, totalWidth * CGFloat(clamped))
    }

    private var emptyCopy: String {
        kind == .expense ? "No expenses in this view." : "No income in this view."
    }
}
