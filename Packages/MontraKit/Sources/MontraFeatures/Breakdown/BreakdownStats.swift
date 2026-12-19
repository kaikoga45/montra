import Foundation
import MontraDomain

// MARK: - BreakdownStats

/// Summary statistics shown on the Breakdown screen for either expenses or income.
struct BreakdownStats: Equatable {
    var averagePerDay: Decimal
    var topCategory: BreakdownRow?
    var previousMonthTotal: Decimal
    var deltaFromPreviousMonth: Decimal
}
