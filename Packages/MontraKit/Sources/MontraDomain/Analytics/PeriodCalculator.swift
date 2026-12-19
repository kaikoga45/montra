import Foundation

/// Calendar-aware period math. Every helper takes an explicit `Calendar` so callers and tests
/// can inject the user's calendar, time zone and first weekday.
public enum PeriodCalculator {

    /// Returns the inclusive range for `period` containing `date`, or `nil` for `.allTime`
    /// (unbounded history). Month and year ranges cover the whole calendar month/year, not just
    /// the portion up to `date`.
    public static func range(for period: Period, containing date: Date, calendar: Calendar) -> DateRange? {
        switch period {
        case .month:
            return calendarRange(.month, containing: date, calendar: calendar)
        case .year:
            return calendarRange(.year, containing: date, calendar: calendar)
        case .allTime:
            return nil
        }
    }

    /// Inclusive range for the calendar month immediately preceding the month containing `date`.
    public static func previousMonthRange(containing date: Date, calendar: Calendar) -> DateRange {
        let monthStart = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        let previousStart = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart
        return calendarRange(.month, containing: previousStart, calendar: calendar)
            ?? DateRange(start: previousStart, end: endOfDay(for: previousStart, calendar: calendar))
    }

    /// Inclusive range for the period immediately preceding the period containing `date`.
    /// Returns `nil` for `.allTime`.
    public static func previousPeriodRange(for period: Period, containing date: Date, calendar: Calendar) -> DateRange? {
        switch period {
        case .allTime:
            return nil
        case .month, .year:
            let component: Calendar.Component = (period == .month) ? .month : .year
            let currentStart = calendar.dateInterval(of: component, for: date)?.start ?? calendar.startOfDay(for: date)
            let previousStart = calendar.date(byAdding: component, value: -1, to: currentStart) ?? currentStart
            return calendarRange(component, containing: previousStart, calendar: calendar)
        }
    }

    /// Number of calendar days covered by `range`.
    public static func dayCount(in range: DateRange, calendar: Calendar) -> Int {
        range.dayCount(calendar: calendar)
    }

    /// Start-of-day dates for every day in `range`, oldest first.
    public static func days(in range: DateRange, calendar: Calendar) -> [Date] {
        var result: [Date] = []
        let lastDay = calendar.startOfDay(for: range.end)
        var day = calendar.startOfDay(for: range.start)
        while day <= lastDay {
            result.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
            day = next
        }
        return result
    }

    /// The last instant of the calendar day containing `date`.
    public static func endOfDay(for date: Date, calendar: Calendar) -> Date {
        let dayStart = calendar.startOfDay(for: date)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart), nextDay > dayStart else {
            return dayStart.addingTimeInterval(86_400 - 0.001)
        }
        return lastInstant(before: nextDay)
    }

    // MARK: - Private

    /// Inclusive range for a single calendar component (`.month` or `.year`).
    private static func calendarRange(
        _ component: Calendar.Component,
        containing date: Date,
        calendar: Calendar
    ) -> DateRange? {
        if let interval = calendar.dateInterval(of: component, for: date) {
            return DateRange(start: interval.start, end: lastInstant(before: interval.end))
        }
        guard component == .month else { return nil }
        let monthStart = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        let fallbackEnd = calendar.date(byAdding: .month, value: 1, to: monthStart)
            .map { lastInstant(before: $0) }
            ?? endOfDay(for: monthStart, calendar: calendar)
        return DateRange(start: monthStart, end: fallbackEnd)
    }

    /// Returns a `Date` 1 millisecond before `boundary`; formatting it still yields the final day
    /// while remaining an inclusive upper bound for real transaction timestamps.
    private static func lastInstant(before boundary: Date) -> Date {
        boundary.addingTimeInterval(-0.001)
    }
}
