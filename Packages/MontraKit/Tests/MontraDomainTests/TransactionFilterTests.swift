import XCTest
@testable import MontraDomain

final class TransactionFilterTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private var personal: Profile!
    private var family: Profile!
    private var food: MontraDomain.Category!
    private var salary: MontraDomain.Category!
    private var data: AppData!
    private var lunch: Transaction!
    private var snack: Transaction!
    private var salaryTx: Transaction!
    private var transfer: Transaction!

    override func setUp() {
        super.setUp()
        let categories = TestSupport.makeCategories()
        food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        salary = TestSupport.category(named: "Salary", kind: .income, in: categories)
        personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 1_000)
        family = Profile(name: "Family", colorTone: .orange, openingBalance: 500)

        // Local midday keeps each fixture on its intended calendar day in every time zone,
        // matching the filter's day-inclusive bounds (which use Calendar.current).
        let local = TestSupport.localCalendar
        let lunchDate = TestSupport.date(2026, 12, 10, 10, 0, calendar: local)
        let snackDate = TestSupport.date(2026, 12, 11, 11, 0, calendar: local)
        let salaryDate = TestSupport.date(2026, 12, 15, 9, 0, calendar: local)
        let transferDate = TestSupport.date(2026, 12, 12, 8, 0, calendar: local)

        lunch = Transaction(
            id: UUID(),
            kind: .expense,
            amount: 45_000,
            date: lunchDate,
            title: "Lunch",
            details: "Café naïve with team",
            categoryID: food.id,
            profileID: personal.id,
            createdAt: lunchDate
        )
        snack = Transaction(
            id: UUID(),
            kind: .expense,
            amount: 15_000,
            date: snackDate,
            title: "Snacks",
            details: "Café takeaway",
            categoryID: food.id,
            profileID: family.id,
            createdAt: snackDate
        )
        salaryTx = Transaction(
            id: UUID(),
            kind: .income,
            amount: 6_800_000,
            date: salaryDate,
            title: "Salary",
            details: "December payroll",
            categoryID: salary.id,
            profileID: personal.id,
            createdAt: salaryDate
        )
        transfer = Transaction(
            id: UUID(),
            kind: .transfer,
            amount: 500_000,
            date: transferDate,
            title: "Support",
            details: "Rent help",
            categoryID: nil,
            profileID: personal.id,
            transferToProfileID: family.id,
            createdAt: transferDate
        )
        data = AppData(
            profiles: [personal, family],
            categories: categories,
            transactions: [lunch, snack, salaryTx, transfer],
            settings: AppSettings()
        )
    }

    private var allIDs: Set<UUID> { Set(data.transactions.map(\.id)) }

    func testEmptyFilterMatchesEverything() {
        let filter = TransactionFilter()
        let matched = filter.filter(data.transactions, data: data)
        XCTAssertEqual(Set(matched.map(\.id)), allIDs)
        XCTAssertTrue(filter.matches(transfer, data: data))
    }

    func testQueryIsCaseAndDiacriticInsensitiveAcrossFields() {
        // Details, with the accent typed without diacritics and different case.
        let cafe = TransactionFilter(query: "CAFE")
        XCTAssertEqual(Set(cafe.filter(data.transactions, data: data).map(\.id)), [lunch.id, snack.id])
        XCTAssertTrue(cafe.matches(snack, data: data))

        // Title
        XCTAssertTrue(TransactionFilter(query: "salar").matches(salaryTx, data: data))
        XCTAssertFalse(TransactionFilter(query: "salar").matches(lunch, data: data))

        // MontraDomain.Category name
        let foodMatches = TransactionFilter(query: "foOd").filter(data.transactions, data: data)
        XCTAssertEqual(Set(foodMatches.map(\.id)), [lunch.id, snack.id])

        // Profile name (source)
        let personalMatches = TransactionFilter(query: "PERSONAL").filter(data.transactions, data: data)
        XCTAssertEqual(Set(personalMatches.map(\.id)), [lunch.id, salaryTx.id, transfer.id])

        // Profile name (transfer destination)
        let familyMatches = TransactionFilter(query: "family").filter(data.transactions, data: data)
        XCTAssertEqual(Set(familyMatches.map(\.id)), [snack.id, transfer.id])

        // No match
        XCTAssertTrue(TransactionFilter(query: "xyzqq").filter(data.transactions, data: data).isEmpty)
    }

    func testQueryIsTrimmed() {
        let filter = TransactionFilter(query: "   Lunch   ")
        XCTAssertEqual(filter.filter(data.transactions, data: data).map(\.id), [lunch.id])
        XCTAssertTrue(filter.matches(lunch, data: data))
    }

    func testProfileFilterIncludesTransfersOnEitherSide() {
        let personalFilter = TransactionFilter(profileIDs: [personal.id])
        XCTAssertEqual(Set(personalFilter.filter(data.transactions, data: data).map(\.id)), [lunch.id, salaryTx.id, transfer.id])

        let familyFilter = TransactionFilter(profileIDs: [family.id])
        XCTAssertEqual(Set(familyFilter.filter(data.transactions, data: data).map(\.id)), [snack.id, transfer.id])

        let bothFilter = TransactionFilter(profileIDs: [personal.id, family.id])
        XCTAssertEqual(Set(bothFilter.filter(data.transactions, data: data).map(\.id)), allIDs)

        let emptyFilter = TransactionFilter(profileIDs: [])
        XCTAssertTrue(emptyFilter.filter(data.transactions, data: data).isEmpty)
    }

    func testCategoryFilterExcludesTransfers() {
        let foodFilter = TransactionFilter(categoryIDs: [food.id])
        XCTAssertEqual(Set(foodFilter.filter(data.transactions, data: data).map(\.id)), [lunch.id, snack.id])
        XCTAssertFalse(foodFilter.matches(transfer, data: data))
        XCTAssertTrue(foodFilter.matches(lunch, data: data))

        let salaryFilter = TransactionFilter(categoryIDs: [salary.id])
        XCTAssertEqual(salaryFilter.filter(data.transactions, data: data).map(\.id), [salaryTx.id])
    }

    func testDateBoundsAreInclusive() {
        let exactFrom = TransactionFilter(from: transfer.date)
        XCTAssertTrue(exactFrom.matches(transfer, data: data))
        XCTAssertFalse(exactFrom.matches(snack, data: data))

        let exactTo = TransactionFilter(to: transfer.date)
        XCTAssertTrue(exactTo.matches(transfer, data: data))
        XCTAssertFalse(exactTo.matches(salaryTx, data: data))

        let range = TransactionFilter(from: lunch.date, to: salaryTx.date)
        XCTAssertEqual(Set(range.filter(data.transactions, data: data).map(\.id)), allIDs)

        let narrow = TransactionFilter(from: snack.date, to: transfer.date)
        XCTAssertEqual(Set(narrow.filter(data.transactions, data: data).map(\.id)), [snack.id, transfer.id])
    }

    func testKindAndIncludeTransfers() {
        XCTAssertEqual(
            TransactionFilter(kind: .expense).filter(data.transactions, data: data).map(\.id).count,
            2
        )
        XCTAssertEqual(Set(TransactionFilter(kind: .income).filter(data.transactions, data: data).map(\.id)), [salaryTx.id])
        XCTAssertEqual(Set(TransactionFilter(kind: .transfer).filter(data.transactions, data: data).map(\.id)), [transfer.id])

        let noTransfers = TransactionFilter(includeTransfers: false)
        XCTAssertEqual(Set(noTransfers.filter(data.transactions, data: data).map(\.id)), [lunch.id, snack.id, salaryTx.id])
        XCTAssertFalse(noTransfers.matches(transfer, data: data))
        XCTAssertTrue(TransactionFilter(kind: .transfer, includeTransfers: false).filter(data.transactions, data: data).isEmpty)
    }

    func testCriteriaCombineWithAndSemantics() {
        let filter = TransactionFilter(query: "cafe", profileIDs: [family.id], from: snack.date, to: snack.date, kind: .expense)
        XCTAssertEqual(filter.filter(data.transactions, data: data).map(\.id), [snack.id])
        XCTAssertFalse(filter.matches(lunch, data: data))

        let contradictory = TransactionFilter(query: "salary", categoryIDs: [food.id])
        XCTAssertTrue(contradictory.filter(data.transactions, data: data).isEmpty)
    }
}
