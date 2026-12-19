import Foundation
import MontraDomain

// MARK: - BreakdownDateSelection

/// A date selection shared by the Breakdown screen and the Date Range sheet: either a domain
/// preset (Month, Year, All Time, Last month, Last 3 months) or a custom inclusive range.
enum BreakdownDateSelection: Equatable {
    case preset(DateRangePreset)
    case custom(DateRange)

    /// Resolved inclusive range relative to `date`; `nil` means unbounded (All Time).
    func range(containing date: Date, calendar: Calendar = .current) -> DateRange? {
        switch self {
        case .preset(let preset):
            return preset.range(containing: date, calendar: calendar)
        case .custom(let range):
            return range
        }
    }
}

extension BreakdownDateSelection {

    /// Presents a Transactions date filter as a date-selection state.
    init(dateFilter: TransactionDateFilter) {
        switch dateFilter {
        case .month:
            self = .preset(.month)
        case .year:
            self = .preset(.year)
        case .allTime:
            self = .preset(.allTime)
        case .custom(let range):
            self = .custom(range)
        }
    }

    /// Maps a Date Range sheet result back to the Transactions filter: Month, Year and All Time
    /// stay fixed periods; Last month, Last 3 months and custom dates become `.custom(range)`.
    func transactionDateFilter(
        containing date: Date,
        calendar: Calendar = .current
    ) -> TransactionDateFilter {
        switch self {
        case .preset(.month):
            return .month
        case .preset(.year):
            return .year
        case .preset(.allTime):
            return .allTime
        case .preset(let preset):
            guard let range = preset.range(containing: date, calendar: calendar) else {
                return .allTime
            }
            return .custom(range)
        case .custom(let range):
            return .custom(range)
        }
    }
}
