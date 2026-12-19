import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OnboardingWealthChart

/// Static illustration of a wealth line chart with a guide line and a day tooltip.
/// This is decorative artwork inside the onboarding mock panel, not an interactive control.
struct OnboardingWealthChart: View {
    private let linePoints: [CGPoint] = [
        CGPoint(x: 5, y: 83.5),
        CGPoint(x: 45, y: 75.5),
        CGPoint(x: 80, y: 79.5),
        CGPoint(x: 120, y: 58),
        CGPoint(x: 180, y: 37),
        CGPoint(x: 240, y: 24.5),
        CGPoint(x: 276, y: 14.5),
    ]
    private let referenceSize = CGSize(width: 297, height: 110)
    private let baselineY: CGFloat = 104
    private let guideCenterX: CGFloat = 164
    private let tooltipWidth: CGFloat = 154
    private let tooltipHeight: CGFloat = 56
    private let tooltipTop: CGFloat = 2

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let guidePosition = guideCenterX / referenceSize.width * size.width
            let tooltipCenterX = min(max(tooltipWidth / 2, guidePosition), max(tooltipWidth / 2, size.width - tooltipWidth / 2))

            ZStack(alignment: .topLeading) {
                OnboardingWealthAreaShape(
                    points: linePoints,
                    referenceSize: referenceSize,
                    baselineY: baselineY
                )
                .fill(MontraColor.green.opacity(0.13))

                OnboardingWealthLineShape(points: linePoints, referenceSize: referenceSize)
                    .stroke(
                        MontraColor.green,
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                    )

                Rectangle()
                    .fill(MontraColor.accent)
                    .frame(width: 2, height: size.height)
                    .position(x: guidePosition, y: size.height / 2)

                tooltip
                    .frame(width: tooltipWidth, height: tooltipHeight)
                    .position(x: tooltipCenterX, y: tooltipTop + tooltipHeight / 2)
            }
            .frame(width: size.width, height: size.height)
        }
        .accessibilityHidden(true)
    }

    private var tooltip: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Sat, Dec 12")
                .font(MontraFont.footnote)
            Text(CurrencyFormatter.format(Decimal(47_640_000), currency: .idr))
                .font(MontraFont.subhead)
        }
        .foregroundColor(MontraColor.background)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                .fill(MontraColor.label)
        )
    }
}

// MARK: - Shapes

private struct OnboardingWealthLineShape: Shape {
    let points: [CGPoint]
    let referenceSize: CGSize

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let scaled = points.map { point in
            CGPoint(
                x: rect.minX + point.x / referenceSize.width * rect.width,
                y: rect.minY + point.y / referenceSize.height * rect.height
            )
        }
        guard let first = scaled.first else { return path }
        path.move(to: first)
        for point in scaled.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }
}

private struct OnboardingWealthAreaShape: Shape {
    let points: [CGPoint]
    let referenceSize: CGSize
    let baselineY: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let scaled = points.map { point in
            CGPoint(
                x: rect.minX + point.x / referenceSize.width * rect.width,
                y: rect.minY + point.y / referenceSize.height * rect.height
            )
        }
        guard let first = scaled.first, let last = scaled.last else { return path }
        let baseline = rect.minY + baselineY / referenceSize.height * rect.height
        path.move(to: CGPoint(x: first.x, y: baseline))
        for point in scaled {
            path.addLine(to: point)
        }
        path.addLine(to: CGPoint(x: last.x, y: baseline))
        path.closeSubpath()
        return path
    }
}
