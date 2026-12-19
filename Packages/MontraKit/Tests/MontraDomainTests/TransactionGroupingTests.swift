import XCTest
@testable import MontraDomain

final class TransactionGroupingTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar

    private func transaction(
        _ title: String,
        date: Date,
        createdAt: Date? = nil,
        id: UUID = UUID()
    ) -> Transaction {
        Transaction(
            id: id,
            kind: .expense,
            amount: 10,
            date: date,
            title: title,
            categoryID: nil,
            profileID: UUID(),
            createdAt: createdAt ?? date
        )
    }

    func testGroupsByDayNewestDayFirst() {
        let dec10 = transaction("Dec 10", date: TestSupport.date(2026, 12, 10, 9))
        let dec12Morning = transaction("Dec 12 morning", date: TestSupport.date(2026, 12, 12, 8))
        let dec12Evening = transaction("Dec 12 evening", date: TestSupport.date(2026, 12, 12, 20))
        let dec13 = transaction("Dec 13", date: TestSupport.date(2026, 12, 13, 1))

        let sections = TransactionGrouping.groupedByDay([dec10, dec12Morning, dec13, dec12Evening], calendar: calendar)

        XCTAssertEqual(sections.count, 3)
        XCTAssertEqual(sections.map(\.day), [
            TestSupport.date(2026, 12, 13, 0),
            TestSupport.date(2026, 12, 12, 0),
            TestSupport.date(2026, 12, 10, 0),
        ])
        XCTAssertEqual(sections[0].transactions.map(\.id), [dec13.id])
        XCTAssertEqual(sections[1].transactions.map(\.id), [dec12Evening.id, dec12Morning.id])
        XCTAssertEqual(sections[2].transactions.map(\.id), [dec10.id])
        XCTAssertTrue(sections.allSatisfy { calendar.startOfDay(for: $0.day) == $0.day })
    }

    func testSameInstantOrdersByCreatedAtThenIDDeterministically() {
        let instant = TestSupport.date(2026, 12, 12, 10)
        let earlierCreated = transaction("Earlier created", date: instant, createdAt: TestSupport.date(2026, 12, 1, 8))
        let laterCreated = transaction("Later created", date: instant, createdAt: TestSupport.date(2026, 12, 2, 8))

        let sections = TransactionGrouping.groupedByDay([earlierCreated, laterCreated], calendar: calendar)
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections[0].transactions.map(\.id), [laterCreated.id, earlierCreated.id])

        let highID = transaction("High ID", date: instant, createdAt: instant, id: UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF") ?? UUID())
        let lowID = transaction("Low ID", date: instant, createdAt: instant, id: UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID())
        let tied = TransactionGrouping.groupedByDay([lowID, highID], calendar: calendar)
        XCTAssertEqual(tied[0].transactions.map(\.id), [highID.id, lowID.id])
    }

    func testEmptyInputProducesNoSections() {
        XCTAssertTrue(TransactionGrouping.groupedByDay([], calendar: calendar).isEmpty)
    }

    func testDayBoundaryRespectsCalendarTimeZone() {
        // 2026-12-12 23:30 UTC is still Dec 12 in UTC but Dec 13 in a UTC+2 calendar.
        let lateUTC = transaction("Late UTC", date: TestSupport.date(2026, 12, 12, 23, 30))
        XCTAssertEqual(TransactionGrouping.groupedByDay([lateUTC], calendar: calendar).first?.day, TestSupport.date(2026, 12, 12, 0))

        var plusTwo = calendar
        plusTwo.timeZone = TimeZone(secondsFromGMT: 2 * 3600) ?? .gmt
        XCTAssertEqual(TransactionGrouping.groupedByDay([lateUTC], calendar: plusTwo).first?.day, TestSupport.date(2026, 12, 13, 0, calendar: plusTwo))
    }
}
