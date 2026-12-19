import Foundation

/// Transactions period filter state. The default is `.month`; `.custom` covers custom dates and
/// quick ranges such as Last month / Last 3 months.
public enum TransactionDateFilter: Equatable, Hashable, Sendable {
    case month
    case year
    case allTime
    case custom(DateRange)

    /// Inclusive date range for the filter, or `nil` for `.allTime` (unbounded / no date
    /// restriction, so the transaction filter uses `from = nil`, `to = nil`).
    public func range(containing date: Date, calendar: Calendar) -> DateRange? {
        switch self {
        case .month:
            return PeriodCalculator.range(for: .month, containing: date, calendar: calendar)
        case .year:
            return PeriodCalculator.range(for: .year, containing: date, calendar: calendar)
        case .allTime:
            return nil
        case .custom(let range):
            return range
        }
    }

    /// True only for `.month`, the default filter.
    public var isDefault: Bool { self == .month }
}
