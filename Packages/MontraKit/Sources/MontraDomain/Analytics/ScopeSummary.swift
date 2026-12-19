import Foundation

/// Overview summary for a period and optional profile scope.
public struct ScopeSummary: Equatable, Hashable, Sendable {
    /// Current total wealth: consolidated balance, or the selected profile's balance.
    public var totalWealth: Decimal
    /// Net change over the selected period. Includes income, expenses and (for a single profile)
    /// transfers in/out. For all profiles transfers cancel out.
    public var periodChange: Decimal
    /// Income received during the period (positive magnitude).
    public var income: Decimal
    /// Expenses paid during the period (positive magnitude).
    public var expenses: Decimal
    /// Lowercase period label: `this week`, `this month` or `this year`.
    public var periodLabel: String

    public init(
        totalWealth: Decimal,
        periodChange: Decimal,
        income: Decimal,
        expenses: Decimal,
        periodLabel: String
    ) {
        self.totalWealth = totalWealth
        self.periodChange = periodChange
        self.income = income
        self.expenses = expenses
        self.periodLabel = periodLabel
    }

    /// Net income minus expenses for the period (excludes transfers).
    public var net: Decimal { income - expenses }
}
