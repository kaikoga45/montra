import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OnboardingWealthMock

/// Miniature total-wealth card with a mocked wealth chart and scrubbing tooltip.
struct OnboardingWealthMock: View {
    var body: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            header

            Text(CurrencyFormatter.format(Decimal(48_290_500), currency: .idr))
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)

            OnboardingWealthChart()
                .frame(height: 110)

            xAxisLabels
        }
        .padding(MontraSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                .fill(MontraColor.surface)
        )
        .padding(MontraSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var header: some View {
        HStack(spacing: MontraSpacing.sm) {
            Text("TOTAL WEALTH · ALL PROFILES")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 0)

            Text("Month")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.accent)
                .lineLimit(1)
        }
    }

    private var xAxisLabels: some View {
        HStack(spacing: 0) {
            Text("Jul")
            Spacer(minLength: 0)
            Text("Sep")
            Spacer(minLength: 0)
            Text("Nov")
            Spacer(minLength: 0)
            Text("Dec")
        }
        .font(MontraFont.caption)
        .foregroundColor(MontraColor.secondaryLabel)
        .lineLimit(1)
    }
}
