import Foundation
@testable import MontraDomain

enum TestSupport {
    /// Gregorian calendar in UTC, weeks starting on Monday.
    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// Gregorian calendar in the device's current time zone (matches CSV export/import dates).
    static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 12,
        _ minute: Int = 0,
        _ second: Int = 0,
        calendar: Calendar = utcCalendar
    ) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }

    static func dec(_ string: String) -> Decimal {
        Decimal(string: string, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }

    static func double(_ value: Decimal) -> Double {
        NSDecimalNumber(decimal: value).doubleValue
    }

    /// Standard category fixture: all default categories with their ids preserved.
    static func makeCategories() -> [MontraDomain.Category] {
        SeedData.defaultCategories
    }

    static func category(named name: String, kind: CategoryKind, in categories: [MontraDomain.Category]) -> MontraDomain.Category? {
        categories.first(where: { $0.name == name && $0.kind == kind })
    }
}
