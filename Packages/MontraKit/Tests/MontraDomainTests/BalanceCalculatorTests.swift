import XCTest
@testable import MontraDomain

final class BalanceCalculatorTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar

    private func makeData() -> (AppData, Profile, Profile, Profile, MontraDomain.Category, MontraDomain.Category) {
        let categories = TestSupport.makeCategories()
        let food = TestSupport.category(named: "Food", kind: .expense, in: categories) ?? categories[0]
        let salary = TestSupport.category(named: "Salary", kind: .income, in: categories) ?? categories[0]
        let personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 1_000)
        let family = Profile(name: "Family", colorTone: .orange, openingBalance: 500)
        let business = Profile(name: "Business", colorTone: .purple, openingBalance: 0)
        let data = AppData(
            profiles: [personal, family, business],
            categories: categories,
            transactions: [],
            settings: AppSettings()
        )
        return (data, personal, family, business, food, salary)
    }

    func testBalancesIncludeIncomeExpenseAndTransfers() {
        var (data, personal, family, business, food, salary) = makeData()
        data.transactions = [
            Transaction(kind: .income, amount: 200, date: TestSupport.date(2026, 12, 1), title: "Salary", categoryID: salary.id, profileID: personal.id),
            Transaction(kind: .expense, amount: 50, date: TestSupport.date(2026, 12, 2), title: "Food", categoryID: food.id, profileID: personal.id),
            Transaction(kind: .transfer, amount: 100, date: TestSupport.date(2026, 12, 3), title: "Transfer", profileID: personal.id, transferToProfileID: family.id),
            Transaction(kind: .expense, amount: 25, date: TestSupport.date(2026, 12, 4), title: "Food", categoryID: food.id, profileID: family.id),
        ]

        XCTAssertEqual(BalanceCalculator.balance(for: personal.id, in: data), 1_050)
        XCTAssertEqual(BalanceCalculator.balance(for: family.id, in: data), 575)
        XCTAssertEqual(BalanceCalculator.balance(for: business.id, in: data), 0)

        let balances = BalanceCalculator.balances(in: data)
        XCTAssertEqual(balances.count, 3)
        XCTAssertEqual(balances[personal.id], 1_050)
        XCTAssertEqual(balances[family.id], 575)
        XCTAssertEqual(balances[business.id], 0)

        // Transfers are internal: consolidated wealth is opening + income - expenses.
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), 1_625)
    }

    func testBalancesWithNoTransactionsEqualOpeningBalances() {
        let (data, personal, family, business, _, _) = makeData()
        XCTAssertEqual(BalanceCalculator.balance(for: personal.id, in: data), 1_000)
        XCTAssertEqual(BalanceCalculator.balance(for: family.id, in: data), 500)
        XCTAssertEqual(BalanceCalculator.balance(for: business.id, in: data), 0)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), 1_500)
    }

    func testUnknownProfileHasZeroBalanceAndIsNotInBalancesMap() {
        let (data, _, _, _, _, _) = makeData()
        let stranger = UUID()
        XCTAssertEqual(BalanceCalculator.balance(for: stranger, in: data), 0)
        XCTAssertNil(BalanceCalculator.balances(in: data)[stranger])
    }

    func testTransferToMissingProfileDoesNotCreatePhantomBalance() {
        var (data, personal, _, _, _, salary) = makeData()
        data.transactions = [
            Transaction(kind: .transfer, amount: 300, date: TestSupport.date(2026, 12, 3), title: "Transfer", profileID: personal.id, transferToProfileID: UUID()),
        ]
        let balances = BalanceCalculator.balances(in: data)
        XCTAssertEqual(balances.count, 3)
        XCTAssertEqual(balances[personal.id], 700)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), 1_200)

        // A transaction referencing an unknown profile is ignored entirely.
        data.transactions = [
            Transaction(kind: .income, amount: 500, date: TestSupport.date(2026, 12, 3), title: "Salary", categoryID: salary.id, profileID: UUID()),
        ]
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), 1_500)
    }

    func testConsolidatedBalanceMatchesSumOfBalances() {
        var (data, _, _, _, food, salary) = makeData()
        data.transactions = [
            Transaction(kind: .income, amount: 250, date: TestSupport.date(2026, 12, 1), title: "Salary", categoryID: salary.id, profileID: data.profiles[1].id),
            Transaction(kind: .expense, amount: 75, date: TestSupport.date(2026, 12, 2), title: "Food", categoryID: food.id, profileID: data.profiles[2].id),
        ]
        let sum = BalanceCalculator.balances(in: data).values.reduce(Decimal(0), +)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), sum)
        XCTAssertEqual(sum, 1_675)
    }
}
