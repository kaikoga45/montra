import XCTest
@testable import MontraDomain

final class DateRangePresetTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private let december = TestSupport.date(2026, 12, 17, 15, 30)

    // MARK: - Shape

    func testCasesIDsAndTitles() {
        XCTAssertEqual(DateRangePreset.allCases, [.month, .year, .allTime, .lastMonth, .last3Months])
        XCTAssertEqual(DateRangePreset.allCases.map(\.id), ["month", "year", "allTime", "lastMonth", "last3Months"])
        XCTAssertEqual(DateRangePreset.allCases.map(\.title), ["Month", "Year", "All Time", "Last month", "Last 3 months"])
        for preset in DateRangePreset.allCases {
            XCTAssertEqual(preset.id, preset.rawValue)
        }
    }

    // MARK: - Ranges (December 2026)

    func testRangesForDecember2026() throws {
        let month = try XCTUnwrap(DateRangePreset.month.range(containing: december, calendar: calendar))
        XCTAssertEqual(month.start, TestSupport.date(2026, 12, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(month.end, inSameDayAs: TestSupport.date(2026, 12, 31)))
        XCTAssertEqual(month, PeriodCalculator.range(for: .month, containing: december, calendar: calendar))
        XCTAssertEqual(month.dayCount(calendar: calendar), 31)

        let year = try XCTUnwrap(DateRangePreset.year.range(containing: december, calendar: calendar))
        XCTAssertEqual(year.start, TestSupport.date(2026, 1, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(year.end, inSameDayAs: TestSupport.date(2026, 12, 31)))
        XCTAssertEqual(year, PeriodCalculator.range(for: .year, containing: december, calendar: calendar))
        XCTAssertEqual(year.dayCount(calendar: calendar), 365)

        XCTAssertNil(DateRangePreset.allTime.range(containing: december, calendar: calendar))

        let lastMonth = try XCTUnwrap(DateRangePreset.lastMonth.range(containing: december, calendar: calendar))
        XCTAssertEqual(lastMonth.start, TestSupport.date(2026, 11, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(lastMonth.end, inSameDayAs: TestSupport.date(2026, 11, 30)))
        XCTAssertEqual(lastMonth.dayCount(calendar: calendar), 30)

        let last3 = try XCTUnwrap(DateRangePreset.last3Months.range(containing: december, calendar: calendar))
        XCTAssertEqual(last3.start, TestSupport.date(2026, 10, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(last3.end, inSameDayAs: TestSupport.date(2026, 12, 31)))
        XCTAssertEqual(last3.dayCount(calendar: calendar), 92) // 31 + 30 + 31
    }

    func testLastThreeMonthsRangeAcrossYearBoundary() throws {
        // January 2027: December 2026 + January 2027 ... plus November 2026 = Nov 1 2026 – Jan 31 2027.
        let january = TestSupport.date(2027, 1, 15, 9, 0)
        let januaryLast3 = try XCTUnwrap(DateRangePreset.last3Months.range(containing: january, calendar: calendar))
        XCTAssertEqual(januaryLast3.start, TestSupport.date(2026, 11, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(januaryLast3.end, inSameDayAs: TestSupport.date(2027, 1, 31)))
        XCTAssertEqual(januaryLast3.dayCount(calendar: calendar), 92) // 30 + 31 + 31

        // February 2027: December 2026, January 2027 and February 2027.
        let february = TestSupport.date(2027, 2, 15, 9, 0)
        let februaryLast3 = try XCTUnwrap(DateRangePreset.last3Months.range(containing: february, calendar: calendar))
        XCTAssertEqual(februaryLast3.start, TestSupport.date(2026, 12, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(februaryLast3.end, inSameDayAs: TestSupport.date(2027, 2, 28)))
        XCTAssertEqual(februaryLast3.dayCount(calendar: calendar), 90) // 31 + 31 + 28

        let februaryLastMonth = try XCTUnwrap(DateRangePreset.lastMonth.range(containing: february, calendar: calendar))
        XCTAssertEqual(februaryLastMonth.start, TestSupport.date(2027, 1, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(februaryLastMonth.end, inSameDayAs: TestSupport.date(2027, 1, 31)))
    }

    func testLastThreeMonthsInLeapYearIncludesFebruary29() throws {
        let february2028 = TestSupport.date(2028, 2, 10, 12, 0)
        let range = try XCTUnwrap(DateRangePreset.last3Months.range(containing: february2028, calendar: calendar))
        XCTAssertEqual(range.start, TestSupport.date(2027, 12, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(range.end, inSameDayAs: TestSupport.date(2028, 2, 29)))
        XCTAssertEqual(range.dayCount(calendar: calendar), 91) // 31 + 31 + 29
    }

    // MARK: - Subtitles

    func testSubtitlesForDecember2026() {
        XCTAssertEqual(DateRangePreset.month.subtitle(containing: december, calendar: calendar), "Dec 1 – Dec 31, 2026")
        XCTAssertEqual(DateRangePreset.year.subtitle(containing: december, calendar: calendar), "Jan 1 – Dec 31, 2026")
        XCTAssertEqual(DateRangePreset.allTime.subtitle(containing: december, calendar: calendar), "All transactions")
        XCTAssertEqual(DateRangePreset.lastMonth.subtitle(containing: december, calendar: calendar), "Nov 2026")
        XCTAssertEqual(DateRangePreset.last3Months.subtitle(containing: december, calendar: calendar), "Oct – Dec 2026")
    }

    func testSubtitlesUseEnDashAndExactCopy() {
        let monthSubtitle = DateRangePreset.month.subtitle(containing: december, calendar: calendar)
        let yearSubtitle = DateRangePreset.year.subtitle(containing: december, calendar: calendar)
        let last3Subtitle = DateRangePreset.last3Months.subtitle(containing: december, calendar: calendar)
        XCTAssertTrue(monthSubtitle.contains("\u{2013}"), "Expected en dash in \(monthSubtitle)")
        XCTAssertFalse(monthSubtitle.contains("-"), "Expected no hyphen in \(monthSubtitle)")
        XCTAssertTrue(yearSubtitle.contains("\u{2013}"))
        XCTAssertTrue(last3Subtitle.contains("\u{2013}"))
        XCTAssertEqual(Array(monthSubtitle.unicodeScalars).filter { $0.value == 0x2013 }.count, 1)
        XCTAssertEqual(Array(last3Subtitle.unicodeScalars).filter { $0.value == 0x2013 }.count, 1)
    }

    func testSubtitlesInOtherMonthsAndAcrossYears() {
        let january = TestSupport.date(2027, 1, 15, 9, 0)
        XCTAssertEqual(DateRangePreset.month.subtitle(containing: january, calendar: calendar), "Jan 1 – Jan 31, 2027")
        XCTAssertEqual(DateRangePreset.year.subtitle(containing: january, calendar: calendar), "Jan 1 – Dec 31, 2027")
        XCTAssertEqual(DateRangePreset.lastMonth.subtitle(containing: january, calendar: calendar), "Dec 2026")
        XCTAssertEqual(DateRangePreset.last3Months.subtitle(containing: january, calendar: calendar), "Nov 2026 – Jan 2027")

        let february = TestSupport.date(2027, 2, 15, 9, 0)
        XCTAssertEqual(DateRangePreset.month.subtitle(containing: february, calendar: calendar), "Feb 1 – Feb 28, 2027")
        XCTAssertEqual(DateRangePreset.lastMonth.subtitle(containing: february, calendar: calendar), "Jan 2027")
        XCTAssertEqual(DateRangePreset.last3Months.subtitle(containing: february, calendar: calendar), "Dec 2026 – Feb 2027")

        let februaryLeap = TestSupport.date(2028, 2, 10, 12, 0)
        XCTAssertEqual(DateRangePreset.month.subtitle(containing: februaryLeap, calendar: calendar), "Feb 1 – Feb 29, 2028")
        XCTAssertEqual(DateRangePreset.lastMonth.subtitle(containing: februaryLeap, calendar: calendar), "Jan 2028")
        XCTAssertEqual(DateRangePreset.last3Months.subtitle(containing: februaryLeap, calendar: calendar), "Dec 2027 – Feb 2028")

        let november = TestSupport.date(2026, 11, 5, 12, 0)
        XCTAssertEqual(DateRangePreset.month.subtitle(containing: november, calendar: calendar), "Nov 1 – Nov 30, 2026")
        XCTAssertEqual(DateRangePreset.lastMonth.subtitle(containing: november, calendar: calendar), "Oct 2026")
        XCTAssertEqual(DateRangePreset.last3Months.subtitle(containing: november, calendar: calendar), "Sep – Nov 2026")
    }

    // MARK: - matching(range:containing:calendar:)

    func testMatchingFindsPresetRanges() throws {
        let month = try XCTUnwrap(DateRangePreset.month.range(containing: december, calendar: calendar))
        let year = try XCTUnwrap(DateRangePreset.year.range(containing: december, calendar: calendar))
        let lastMonth = try XCTUnwrap(DateRangePreset.lastMonth.range(containing: december, calendar: calendar))
        let last3 = try XCTUnwrap(DateRangePreset.last3Months.range(containing: december, calendar: calendar))

        XCTAssertEqual(DateRangePreset.matching(range: month, containing: december, calendar: calendar), .month)
        XCTAssertEqual(DateRangePreset.matching(range: year, containing: december, calendar: calendar), .year)
        XCTAssertEqual(DateRangePreset.matching(range: lastMonth, containing: december, calendar: calendar), .lastMonth)
        XCTAssertEqual(DateRangePreset.matching(range: last3, containing: december, calendar: calendar), .last3Months)
    }

    func testMatchingHandlesCrossYearPresets() throws {
        let february = TestSupport.date(2027, 2, 15, 9, 0)
        let last3 = try XCTUnwrap(DateRangePreset.last3Months.range(containing: february, calendar: calendar))
        XCTAssertEqual(DateRangePreset.matching(range: last3, containing: february, calendar: calendar), .last3Months)

        let lastMonth = try XCTUnwrap(DateRangePreset.lastMonth.range(containing: february, calendar: calendar))
        XCTAssertEqual(DateRangePreset.matching(range: lastMonth, containing: february, calendar: calendar), .lastMonth)

        // December 2026 – February 2027 is not a preset range when evaluated in December 2026.
        XCTAssertNil(DateRangePreset.matching(range: last3, containing: december, calendar: calendar))
    }

    func testMatchingReturnsNilForCustomRanges() throws {
        let custom = DateRange(start: TestSupport.date(2026, 12, 5, 0, 0), end: TestSupport.date(2026, 12, 10, 23, 59))
        XCTAssertNil(DateRangePreset.matching(range: custom, containing: december, calendar: calendar))

        // Partial overlap with the month range is still custom.
        let partial = DateRange(start: TestSupport.date(2026, 12, 1, 0, 0), end: TestSupport.date(2026, 12, 15, 23, 59))
        XCTAssertNil(DateRangePreset.matching(range: partial, containing: december, calendar: calendar))

        let octoberToNovember = DateRange(start: TestSupport.date(2026, 10, 1, 0, 0), end: TestSupport.date(2026, 11, 30, 23, 59))
        XCTAssertNil(DateRangePreset.matching(range: octoberToNovember, containing: december, calendar: calendar))

        // The same December range does not match Month when evaluated relative to November.
        let month = try XCTUnwrap(DateRangePreset.month.range(containing: december, calendar: calendar))
        XCTAssertNil(DateRangePreset.matching(range: month, containing: TestSupport.date(2026, 11, 15, 12, 0), calendar: calendar))
    }

    func testMatchingComparesByCalendarDay() throws {
        // Ranges built with an end-of-day timestamp lacking milliseconds still match by day.
        let month = try XCTUnwrap(DateRangePreset.month.range(containing: december, calendar: calendar))
        let handBuilt = DateRange(
            start: calendar.startOfDay(for: TestSupport.date(2026, 12, 1)),
            end: TestSupport.date(2026, 12, 31, 23, 59, 59)
        )
        XCTAssertLessThan(handBuilt.end, month.end)
        XCTAssertEqual(DateRangePreset.matching(range: handBuilt, containing: december, calendar: calendar), .month)
    }
}
