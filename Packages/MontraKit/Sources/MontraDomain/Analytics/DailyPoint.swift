import Foundation

/// One daily closing balance point in the Overview wealth chart.
public struct DailyPoint: Identifiable, Equatable, Hashable, Sendable {
    /// Start of the calendar day this point represents.
    public var date: Date
    /// Closing balance at the end of `date`.
    public var balance: Decimal

    public init(date: Date, balance: Decimal) {
        self.date = date
        self.balance = balance
    }

    public var id: Date { date }
}
