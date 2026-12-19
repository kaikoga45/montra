import Foundation

/// An inclusive date interval. `start` is the start of the first day and `end` is the last
/// instant of the final day, so both bounds are inclusive when matching transaction dates.
public struct DateRange: Equatable, Hashable, Sendable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }

    /// True when `date` falls inside the inclusive range.
    public func contains(_ date: Date) -> Bool {
        date >= start && date <= end
    }

    /// Number of calendar days covered by the range (always at least 1).
    public func dayCount(calendar: Calendar) -> Int {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        let difference = calendar.dateComponents([.day], from: first, to: last).day ?? 0
        return max(1, difference + 1)
    }

    public var isValid: Bool { start <= end }
}
