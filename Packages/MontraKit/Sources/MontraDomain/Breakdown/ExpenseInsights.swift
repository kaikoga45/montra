import Foundation

/// Insight stats shown on the Breakdown screen.
public struct ExpenseInsights: Equatable, Hashable, Sendable {
    /// Current range total divided by the number of calendar days in the range.
    public var averagePerDay: Decimal
    /// Largest expense category in the unfiltered current range (nil when there are no expenses).
    public var topCategory: BreakdownRow?
    /// Total expenses in the previous calendar month.
    public var previousMonthTotal: Decimal
    /// `currentTotal - previousMonthTotal`; negative means less was spent than the previous month.
    public var deltaFromPreviousMonth: Decimal

    public init(
        averagePerDay: Decimal,
        topCategory: BreakdownRow?,
        previousMonthTotal: Decimal,
        deltaFromPreviousMonth: Decimal
    ) {
        self.averagePerDay = averagePerDay
        self.topCategory = topCategory
        self.previousMonthTotal = previousMonthTotal
        self.deltaFromPreviousMonth = deltaFromPreviousMonth
    }
}
