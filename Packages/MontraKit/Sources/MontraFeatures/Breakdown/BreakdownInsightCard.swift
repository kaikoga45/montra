import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - BreakdownInsightTint

/// Semantic tone of an insight card icon and circle.
enum BreakdownInsightTint: Equatable {
    case positive
    case negative
    case neutral

    var color: Color {
        switch self {
        case .positive: return MontraColor.green
        case .negative: return MontraColor.red
        case .neutral: return MontraColor.accent
        }
    }
}

// MARK: - BreakdownInsightModel

/// Copy and iconography for the month-over-month insight card, derived from the stats.
struct BreakdownInsightModel: Equatable {
    let icon: String
    let tint: BreakdownInsightTint
    let title: String
    let message: String

    /// Returns `nil` when there is no previous-month total to compare against.
    static func make(
        kind: CategoryKind,
        stats: BreakdownStats,
        range: DateRange,
        currency: Currency,
        calendar: Calendar
    ) -> BreakdownInsightModel? {
        let previous = stats.previousMonthTotal
        guard previous > 0 else { return nil }

        let previousDate = calendar.date(byAdding: .month, value: -1, to: range.start) ?? range.start
        let previousName = TxFormat.monthName(previousDate)
        let previousText = CurrencyFormatter.format(previous, currency: currency)
        let delta = stats.deltaFromPreviousMonth

        if delta == 0 {
            return BreakdownInsightModel(
                icon: "equal",
                tint: .neutral,
                title: "Same as \(previousName)",
                message: "No change from last month's \(previousText)."
            )
        }

        let isDown = delta < 0
        let magnitude = isDown ? -delta : delta
        var ratio = magnitude / previous * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &ratio, 0, .plain)
        let percent = NSDecimalNumber(decimal: rounded).intValue
        let magnitudeText = CurrencyFormatter.format(magnitude, currency: currency)

        let isGood: Bool
        switch kind {
        case .expense: isGood = isDown
        case .income: isGood = !isDown
        }

        let direction = isDown ? "Down" : "Up"
        let comparison = isDown ? "less" : "more"
        return BreakdownInsightModel(
            icon: isDown ? "arrow.down.right" : "arrow.up.right",
            tint: isGood ? .positive : .negative,
            title: "\(direction) \(percent)% from \(previousName)",
            message: "\(magnitudeText) \(comparison) than last month's \(previousText)."
        )
    }
}

// MARK: - BreakdownInsightCard

/// Month-over-month insight card [59]: 36pt solid tinted icon circle with a white trending
/// arrow, Subhead title and Footnote comparison line. 64pt tall with 14pt insets.
struct BreakdownInsightCard: View {
    let model: BreakdownInsightModel

    private var color: Color { model.tint.color }

    var body: some View {
        MontraCard(padding: 14) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(color)
                        .frame(width: 36, height: 36)
                    Image(systemName: model.icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(MontraColor.onAccent)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.title)
                        .font(MontraFont.subhead)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(model.message)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .frame(minHeight: 36, alignment: .center)
            .accessibilityElement(children: .combine)
        }
    }
}
