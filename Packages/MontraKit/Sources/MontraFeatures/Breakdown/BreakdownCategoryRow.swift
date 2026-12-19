import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - BreakdownCategoryRow

/// One category row in the Breakdown list [59]: 10pt colored dot, Body name, Footnote share
/// percentage, trailing Subhead amount, and a 6pt tinted progress bar scaled to the share.
/// 47pt tall with 14pt horizontal inset and 8pt vertical inset.
struct BreakdownCategoryRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let row: BreakdownRow
    let kind: CategoryKind
    let currency: Currency

    private var shareText: String {
        String(format: "%.1f%%", min(max(row.share, 0), 1) * 100)
    }

    private var amountText: String {
        TxFormat.signedAmount(for: row, kind: kind, currency: currency)
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(row.name), \(shareText), \(amountText)"))
    }

    private var standardLayout: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    PaletteDot(tone: row.tone, size: 10)
                    Text(row.name)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .lineLimit(1)
                    Text(shareText)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .lineLimit(1)
                }

                Spacer(minLength: MontraSpacing.sm)

                Text(amountText)
                    .font(MontraFont.subhead)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(minHeight: 21)

            bar
        }
    }

    /// Accessibility sizes: name wraps on its own line and share/amount move to a second line
    /// above the bar so values never collide or truncate.
    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 6) {
                PaletteDot(tone: row.tone, size: 10)
                    .padding(.top, 8)
                Text(row.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            HStack(alignment: .firstTextBaseline, spacing: MontraSpacing.sm) {
                Text(shareText)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                Spacer(minLength: MontraSpacing.sm)
                Text(amountText)
                    .font(MontraFont.subhead)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }

            bar
        }
    }

    private var bar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(MontraColor.fill)
                Capsule(style: .continuous)
                    .fill(MontraColor.color(for: row.tone))
                    .frame(width: barWidth(totalWidth: geometry.size.width))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }

    private func barWidth(totalWidth: CGFloat) -> CGFloat {
        let share = min(max(row.share, 0), 1)
        guard share > 0, totalWidth > 0 else { return 0 }
        return max(4, totalWidth * CGFloat(share))
    }
}
