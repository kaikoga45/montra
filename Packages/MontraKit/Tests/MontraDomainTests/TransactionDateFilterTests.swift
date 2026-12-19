import XCTest
@testable import MontraDomain

final class TransactionDateFilterTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private let december = TestSupport.date(2026, 12, 17, 15, 30)

    func testIsDefaultOnlyForMonth() {
        XCTAssertTrue(TransactionDateFilter.month.isDefault)
        XCTAssertFalse(TransactionDateFilter.year.isDefault)
        XCTAssertFalse(TransactionDateFilter.allTime.isDefault)
        let custom = DateRange(start: TestSupport.date(2026, 12, 1), end: TestSupport.date(2026, 12, 31, 23, 59))
        XCTAssertFalse(TransactionDateFilter.custom(custom).isDefault)
    }

    func testRangeForFixedPeriods() {
        XCTAssertEqual(
            TransactionDateFilter.month.range(containing: december, calendar: calendar),
            PeriodCalculator.range(for: .month, containing: december, calendar: calendar)
        )
        XCTAssertEqual(
            TransactionDateFilter.year.range(containing: december, calendar: calendar),
            PeriodCalculator.range(for: .year, containing: december, calendar: calendar)
        )
        XCTAssertNil(TransactionDateFilter.allTime.range(containing: december, calendar: calendar))

        let monthRange = TransactionDateFilter.month.range(containing: december, calendar: calendar)
        XCTAssertEqual(monthRange?.start, TestSupport.date(2026, 12, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(monthRange?.end ?? Date(), inSameDayAs: TestSupport.date(2026, 12, 31)))

        let yearRange = TransactionDateFilter.year.range(containing: december, calendar: calendar)
        XCTAssertEqual(yearRange?.start, TestSupport.date(2026, 1, 1, 0, 0))
        XCTAssertTrue(calendar.isDate(yearRange?.end ?? Date(), inSameDayAs: TestSupport.date(2026, 12, 31)))
    }

    func testRangeForCustomReturnsUnchangedRange() {
        let quickRange = DateRange(start: TestSupport.date(2026, 10, 1, 0, 0), end: TestSupport.date(2026, 12, 31, 23, 59, 59))
        let filter = TransactionDateFilter.custom(quickRange)
        XCTAssertEqual(filter.range(containing: december, calendar: calendar), quickRange)
        // Custom ranges are returned as-is regardless of the reference date or calendar.
        XCTAssertEqual(filter.range(containing: TestSupport.date(2020, 1, 1), calendar: calendar), quickRange)

        let preset = DateRangePreset.last3Months
        let presetRange = preset.range(containing: december, calendar: calendar)
        XCTAssertEqual(presetRange?.start, quickRange.start)
        XCTAssertTrue(calendar.isDate(presetRange?.end ?? Date(), inSameDayAs: quickRange.end))
    }

    func testEquality() {
        let rangeA = DateRange(start: TestSupport.date(2026, 10, 1, 0, 0), end: TestSupport.date(2026, 12, 31, 23, 59))
        let rangeB = DateRange(start: TestSupport.date(2026, 11, 1, 0, 0), end: TestSupport.date(2026, 11, 30, 23, 59))
        XCTAssertEqual(TransactionDateFilter.month, .month)
        XCTAssertEqual(TransactionDateFilter.custom(rangeA), .custom(rangeA))
        XCTAssertNotEqual(TransactionDateFilter.custom(rangeA), .custom(rangeB))
        XCTAssertNotEqual(TransactionDateFilter.month, .year)
        XCTAssertNotEqual(TransactionDateFilter.year, .allTime)
        XCTAssertNotEqual(TransactionDateFilter.month, .custom(rangeA))

        let set: Set<TransactionDateFilter> = [.month, .year, .allTime, .custom(rangeA), .custom(rangeB), .month]
        XCTAssertEqual(set.count, 5)
    }

    func testFilterIntegrationWithDerivedBounds() {
        // The filter's range plugs directly into TransactionFilter's inclusive day bounds.
        let monthRange = TransactionDateFilter.month.range(containing: december, calendar: calendar)
        let yearRange = TransactionDateFilter.year.range(containing: december, calendar: calendar)
        let allTimeRange = TransactionDateFilter.allTime.range(containing: december, calendar: calendar)
        XCTAssertNotNil(monthRange)
        XCTAssertNotNil(yearRange)
        XCTAssertNil(allTimeRange)
        XCTAssertTrue(monthRange?.contains(TestSupport.date(2026, 12, 31, 23, 59, 59)) ?? false)
        XCTAssertFalse(yearRange?.contains(TestSupport.date(2027, 1, 1, 0, 0)) ?? true)
    }
}
