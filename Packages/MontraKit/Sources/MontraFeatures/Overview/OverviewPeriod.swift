import Foundation
import MontraDomain

// MARK: - OverviewPeriod

/// Period selector options for the Overview screen, mapped onto the domain `Period`.
enum OverviewPeriod: String, Hashable, CaseIterable, Identifiable {
    case month
    case year
    case allTime

    var id: String { rawValue }

    /// Title shown inside the segmented control.
    var title: String {
        switch self {
        case .month: return "Month"
        case .year: return "Year"
        case .allTime: return "All Time"
        }
    }

    /// Domain period used by `WealthAnalytics` and `PeriodCalculator`.
    var domainPeriod: Period {
        switch self {
        case .month: return .month
        case .year: return .year
        case .allTime: return .allTime
        }
    }

    /// Target margin, as a fraction of plot width, between a plot edge and the first/last point.
    /// The edge ticks sit on those edge points, so this guarantees their labels stay fully visible.
    private var edgePointMarginFraction: Double {
        switch self {
        case .month:
            // Wide Footnote 13 `Dec 31` labels on tightly packed daily points.
            return 0.075
        case .year:
            // Narrow Caption 11 `Jan` … `Dec` labels; keeps 12 ticks readable across the plot.
            return 0.048
        case .allTime:
            // Footnote 13 four-digit year labels across an arbitrarily long daily series.
            return 0.075
        }
    }

    /// Horizontal breathing room, in x-axis index units, so the first and last tick labels stay
    /// fully visible and centered under their edge points.
    ///
    /// Points sit at x = 0...N-1 and the domain adds half a unit on each side plus this inset,
    /// so an edge point lands at fraction `(0.5 + inset) / (N + 2 * inset)` of the plot width.
    /// Solving that fraction for the target margin yields the inset below, which scales with the
    /// point count (important for All Time, where the series can hold thousands of days).
    func chartEdgeInset(pointCount: Int) -> Double {
        guard pointCount > 1 else { return 0 }
        let margin = edgePointMarginFraction
        let raw = (margin * Double(pointCount) - 0.5) / (1 - 2 * margin)
        return max(0, raw)
    }
}
