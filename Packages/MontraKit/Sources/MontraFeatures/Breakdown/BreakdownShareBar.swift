import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - BreakdownShareBar

/// Stacked share bar: the top three categories in their row tones and the remaining categories
/// aggregated into one tertiary segment, drawn over a capsule fill track.
struct BreakdownShareBar: View {
    let rows: [BreakdownRow]

    var body: some View {
        GeometryReader { geometry in
            let segments = makeSegments()
            let gap: CGFloat = segments.count > 1 ? 2 : 0
            let gapsTotal = gap * CGFloat(max(0, segments.count - 1))
            let available = max(0, geometry.size.width - gapsTotal)

            HStack(spacing: gap) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Rectangle()
                        .fill(segment.color)
                        .frame(width: available * CGFloat(clampShare(segment.share)))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .leading)
        }
        .frame(height: 12)
        .background(Capsule(style: .continuous).fill(MontraColor.fill))
        .clipShape(Capsule(style: .continuous))
        .accessibilityHidden(true)
    }

    // MARK: - Segments

    private func makeSegments() -> [BreakdownShareBarSegment] {
        guard !rows.isEmpty else { return [] }
        let top = rows.prefix(3)
        var segments = top.map { row in
            BreakdownShareBarSegment(share: row.share, color: MontraColor.color(for: row.tone))
        }
        if rows.count > 3 {
            let remainderShare = rows.dropFirst(3).reduce(0.0) { $0 + $1.share }
            if remainderShare > 0.0005 {
                segments.append(
                    BreakdownShareBarSegment(share: remainderShare, color: MontraColor.tertiaryLabel)
                )
            }
        }
        return segments
    }

    private func clampShare(_ share: Double) -> Double {
        guard share.isFinite else { return 0 }
        return min(max(share, 0), 1)
    }
}

// MARK: - BreakdownShareBarSegment

private struct BreakdownShareBarSegment {
    let share: Double
    let color: Color
}
