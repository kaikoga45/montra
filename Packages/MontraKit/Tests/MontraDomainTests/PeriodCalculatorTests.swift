import XCTest
@testable import MontraDomain

final class PeriodCalculatorTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private let now = TestSupport.date(2026, 12, 17, 15, 30)

    // MARK: - Period enum

    func testPeriodCasesTitlesAndLabels() {
        XCTAssertEqual(Period.allCases, [.month, .year, .allTime])
        XCTAssertEqual(Period.allCases.map(\.displayName), ["Month", "Year", "All Time"])
        XCTAssertEqual(Period.allCases.map(\.scopeLabel), ["this month", "this year", "since opening"])
        XCTAssertEqual(Period.month.rawValue, "month")
        XCTAssertEqual(Period.year.rawValue, "year")
        XCTAssertEqual(Period.allTime.rawValue, "allTime")
    }

    // MARK: - Ranges (optional; nil for allTime)

    func testMonthRangeCoversWholeCalendarMonth() throws {
        let range = try XCTUnwrap(PeriodCalculator.range(for: .month, containing: now, calendar: calendar))
        XCTAssertEqual(range.start, TestSupport.date(2026, 12, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(range.end, inSameDayAs: TestSupport.date(2026, 12, 31)))
        XCTAssertTrue(range.contains(TestSupport.date(2026, 12, 1, 0, 1)))
        XCTAssertTrue(range.contains(TestSupport.date(2026, 12, 31, 23, 59, 59)))
        XCTAssertFalse(range.contains(TestSupport.date(2026, 10, 31, 23, 59, 59)))
        XCTAssertFalse(range.contains(TestSupport.date(2027, 1, 1, 0, 0)))
        XCTAssertEqual(range.dayCount(calendar: calendar), 31)
    }

    func testYearRangeCoversWholeYear() throws {
        let range = try XCTUnwrap(PeriodCalculator.range(for: .year, containing: now, calendar: calendar))
        XCTAssertEqual(range.start, TestSupport.date(2026, 1, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(range.end, inSameDayAs: TestSupport.date(2026, 12, 31)))
        XCTAssertEqual(range.dayCount(calendar: calendar), 365)
    }

    func testAllTimeRangeIsNil() {
        XCTAssertNil(PeriodCalculator.range(for: .allTime, containing: now, calendar: calendar))
        XCTAssertNil(PeriodCalculator.previousPeriodRange(for: .allTime, containing: now, calendar: calendar))
    }

    func testMonthRangeUsesInjectedCalendarTimeZone() throws {
        // 2026-12-31 23:30 UTC is already 2027-01-01 in UTC+1, so its month range is January 2027.
        var plusOne = calendar
        plusOne.timeZone = TimeZone(secondsFromGMT: 3600) ?? .gmt
        let instant = TestSupport.date(2026, 12, 31, 23, 30)
        let range = try XCTUnwrap(PeriodCalculator.range(for: .month, containing: instant, calendar: plusOne))
        XCTAssertEqual(range.start, TestSupport.date(2027, 1, 1, 0, 0, calendar: plusOne))
        XCTAssertTrue(plusOne.isDate(range.end, inSameDayAs: TestSupport.date(2027, 1, 31, 12, 0, calendar: plusOne)))
        XCTAssertEqual(range.dayCount(calendar: plusOne), 31)
    }

    // MARK: - Previous month / period

    func testPreviousMonthRange() {
        let previous = PeriodCalculator.previousMonthRange(containing: now, calendar: calendar)
        XCTAssertEqual(previous.start, TestSupport.date(2026, 11, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(previous.end, inSameDayAs: TestSupport.date(2026, 11, 30)))
        XCTAssertEqual(previous.dayCount(calendar: calendar), 30)

        // January rolls back to December of the previous year.
        let january = TestSupport.date(2027, 1, 10)
        let december = PeriodCalculator.previousMonthRange(containing: january, calendar: calendar)
        XCTAssertEqual(december.start, TestSupport.date(2026, 12, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(december.end, inSameDayAs: TestSupport.date(2026, 12, 31)))
    }

    func testPreviousMonthFromEndOfLongMonthHandlesShorterMonth() {
        let marchEnd = TestSupport.date(2026, 3, 31)
        let february = PeriodCalculator.previousMonthRange(containing: marchEnd, calendar: calendar)
        XCTAssertEqual(february.start, TestSupport.date(2026, 2, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(february.end, inSameDayAs: TestSupport.date(2026, 2, 28)))
        XCTAssertEqual(february.dayCount(calendar: calendar), 28)
    }

    func testPreviousPeriodRangeForMonthAndYear() throws {
        let previousMonth = try XCTUnwrap(PeriodCalculator.previousPeriodRange(for: .month, containing: now, calendar: calendar))
        XCTAssertEqual(previousMonth.start, TestSupport.date(2026, 11, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(previousMonth.end, inSameDayAs: TestSupport.date(2026, 11, 30)))

        let previousYear = try XCTUnwrap(PeriodCalculator.previousPeriodRange(for: .year, containing: now, calendar: calendar))
        XCTAssertEqual(previousYear.start, TestSupport.date(2025, 1, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(previousYear.end, inSameDayAs: TestSupport.date(2025, 12, 31)))
        XCTAssertEqual(previousYear.dayCount(calendar: calendar), 365)
    }

    // MARK: - Helpers

    func testDaysListsEveryStartOfDayOldestFirst() throws {
        let range = try XCTUnwrap(PeriodCalculator.range(for: .month, containing: TestSupport.date(2026, 2, 10), calendar: calendar))
        let days = PeriodCalculator.days(in: range, calendar: calendar)
        XCTAssertEqual(days.count, 28)
        XCTAssertEqual(days.first, TestSupport.date(2026, 2, 1, 0, 0))
        XCTAssertEqual(days.last, TestSupport.date(2026, 2, 28, 0, 0))
        XCTAssertTrue(days.allSatisfy { calendar.startOfDay(for: $0) == $0 })
    }

    func testEndOfDay() {
        let nextDayStart = TestSupport.date(2026, 12, 18, 0, 0)
        let end = PeriodCalculator.endOfDay(for: TestSupport.date(2026, 12, 17, 8, 15), calendar: calendar)
        XCTAssertTrue(calendar.isDate(end, inSameDayAs: TestSupport.date(2026, 12, 17)))
        XCTAssertLessThan(end, nextDayStart)
        XCTAssertEqual(end.timeIntervalSince(nextDayStart), -0.001, accuracy: 0.0001)
    }
}
