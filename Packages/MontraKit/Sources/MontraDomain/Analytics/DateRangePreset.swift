import Foundation

/// Single-select date options shared by the Transactions Filter DATE card and the Date Range
/// sheet. Ranges are computed from the injected calendar/date and are inclusive.
public enum DateRangePreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case month
    case year
    case allTime
    case lastMonth
    case last3Months

    public var id: String { rawValue }

    /// Row title: "Month", "Year", "All Time", "Last month", "Last 3 months".
    public var title: String {
        switch self {
        case .month: return "Month"
        case .year: return "Year"
        case .allTime: return "All Time"
        case .lastMonth: return "Last month"
        case .last3Months: return "Last 3 months"
        }
    }

    /// Calendar range for the preset, or `nil` for `.allTime` (unbounded).
    /// - `.month` / `.year`: the current calendar month / year containing `date`.
    /// - `.lastMonth`: the previous calendar month.
    /// - `.last3Months`: the previous two calendar months plus the current month, e.g. for a date
    ///   in December: October 1 – December 31; for a date in February: December 1 – February end.
    public func range(containing date: Date, calendar: Calendar) -> DateRange? {
        switch self {
        case .month:
            return PeriodCalculator.range(for: .month, containing: date, calendar: calendar)
        case .year:
            return PeriodCalculator.range(for: .year, containing: date, calendar: calendar)
        case .allTime:
            return nil
        case .lastMonth:
            return PeriodCalculator.previousMonthRange(containing: date, calendar: calendar)
        case .last3Months:
            guard let current = PeriodCalculator.range(for: .month, containing: date, calendar: calendar) else {
                return nil
            }
            let previousMonth = PeriodCalculator.previousMonthRange(containing: date, calendar: calendar)
            let twoMonthsBack = PeriodCalculator.previousMonthRange(containing: previousMonth.start, calendar: calendar)
            return DateRange(start: twoMonthsBack.start, end: current.end)
        }
    }

    /// Detail text shown under the row title, e.g. "Dec 1 – Dec 31, 2026", "Jan 1 – Dec 31, 2026",
    /// "All transactions", "Nov 2026", "Oct – Dec 2026" (cross-year: "Dec 2026 – Feb 2027").
    /// Uses POSIX en_US month abbreviations and computes everything from the injected calendar/date.
    public func subtitle(containing date: Date, calendar: Calendar) -> String {
        switch self {
        case .allTime:
            return "All transactions"

        case .month, .year:
            guard let presetRange = range(containing: date, calendar: calendar) else { return "" }
            let start = calendar.dateComponents([.year, .month, .day], from: presetRange.start)
            let end = calendar.dateComponents([.year, .month, .day], from: presetRange.end)
            return "\(monthDay(start)) – \(monthDay(end)), \(fourDigitYear(end.year))"

        case .lastMonth:
            guard let presetRange = range(containing: date, calendar: calendar) else { return "" }
            let start = calendar.dateComponents([.year, .month], from: presetRange.start)
            return "\(monthName(start.month)) \(fourDigitYear(start.year))"

        case .last3Months:
            guard let presetRange = range(containing: date, calendar: calendar) else { return "" }
            let start = calendar.dateComponents([.year, .month], from: presetRange.start)
            let end = calendar.dateComponents([.year, .month], from: presetRange.end)
            let startYear = fourDigitYear(start.year)
            let endYear = fourDigitYear(end.year)
            if start.year == end.year {
                return "\(monthName(start.month)) – \(monthName(end.month)) \(endYear)"
            }
            return "\(monthName(start.month)) \(startYear) – \(monthName(end.month)) \(endYear)"
        }
    }

    /// Returns the preset whose calendar range matches `range` (compared by calendar day, so
    /// end-of-day precision differences still match), or `nil` when the range is custom.
    /// `.allTime` is unbounded and therefore never returned.
    public static func matching(range: DateRange, containing date: Date, calendar: Calendar) -> DateRangePreset? {
        for preset in allCases where preset != .allTime {
            guard let presetRange = preset.range(containing: date, calendar: calendar) else { continue }
            let sameStart = calendar.startOfDay(for: presetRange.start) == calendar.startOfDay(for: range.start)
            let sameEnd = calendar.startOfDay(for: presetRange.end) == calendar.startOfDay(for: range.end)
            if sameStart && sameEnd {
                return preset
            }
        }
        return nil
    }

    // MARK: - Date formatting (POSIX en_US abbreviations)

    private static let monthAbbreviations = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]

    private func monthName(_ month: Int?) -> String {
        guard let month, (1...12).contains(month) else { return "" }
        return Self.monthAbbreviations[month - 1]
    }

    private func monthDay(_ components: DateComponents) -> String {
        let day = components.day ?? 1
        return "\(monthName(components.month)) \(day)"
    }

    private func fourDigitYear(_ year: Int?) -> String {
        guard let year else { return "" }
        let digits = String(year)
        if digits.count >= 4 { return digits }
        return String(repeating: "0", count: 4 - digits.count) + digits
    }
}
