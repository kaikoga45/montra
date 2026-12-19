import XCTest
@testable import MontraDomain

final class SeedDataTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar

    func testDefaultCategories() {
        let categories = SeedData.defaultCategories
        XCTAssertEqual(categories.count, 12)
        XCTAssertEqual(categories.filter { $0.kind == .expense }.count, 9)
        XCTAssertEqual(categories.filter { $0.kind == .income }.count, 3)
        XCTAssertEqual(categories.filter { $0.isSystem }.count, 2)
        XCTAssertEqual(categories.filter { $0.isSystem }.map(\.name), ["Uncategorized", "Uncategorized"])
        XCTAssertEqual(categories.filter { $0.isSystem }.compactMap { $0.kind }.sorted { $0.rawValue < $1.rawValue }, [.expense, .income])

        XCTAssertEqual(
            categories.filter { $0.kind == .expense && !$0.isSystem }.map(\.name),
            ["Food", "Housing", "Transport", "Shopping", "Utilities", "Entertainment", "Health", "Education"]
        )
        XCTAssertEqual(categories.filter { $0.kind == .income && !$0.isSystem }.map(\.name), ["Salary", "Freelance"])

        // Fresh ids on every call.
        let second = SeedData.defaultCategories
        XCTAssertNotEqual(categories.first?.id, second.first?.id)
    }

    func testAppDataEmptyContainsDefaultCategories() {
        let empty = AppData.empty()
        XCTAssertTrue(empty.profiles.isEmpty)
        XCTAssertTrue(empty.transactions.isEmpty)
        XCTAssertEqual(empty.categories.count, 12)
        XCTAssertEqual(empty.settings, AppSettings())
        XCTAssertEqual(empty.schemaVersion, 1)
        XCTAssertEqual(empty.settings.currency, .idr)
        XCTAssertEqual(empty.settings.appearance, .system)
        XCTAssertTrue(empty.settings.backupEnabled)
        XCTAssertNil(empty.settings.lastBackupAt)
    }

    func testDemoForDecember2026IsCoordinated() throws {
        let now = TestSupport.date(2026, 12, 17, 15, 0)
        let data = SeedData.demo(now: now, calendar: calendar)

        // Profiles
        XCTAssertEqual(data.profiles.map(\.name), ["Personal", "Family", "Business"])
        XCTAssertEqual(data.profiles.map(\.colorTone), [.blue, .orange, .purple])
        XCTAssertEqual(data.profiles.map(\.openingBalance), [25_000_000, 8_000_000, 5_000_000])
        XCTAssertEqual(data.settings, AppSettings())
        XCTAssertEqual(data.schemaVersion, 1)

        let personal = try XCTUnwrap(data.profiles.first(where: { $0.name == "Personal" }))
        let family = try XCTUnwrap(data.profiles.first(where: { $0.name == "Family" }))
        let business = try XCTUnwrap(data.profiles.first(where: { $0.name == "Business" }))

        // Derived balances
        XCTAssertEqual(BalanceCalculator.balance(for: personal.id, in: data), 27_420_000)
        XCTAssertEqual(BalanceCalculator.balance(for: family.id, in: data), 7_875_000)
        XCTAssertEqual(BalanceCalculator.balance(for: business.id, in: data), 6_435_000)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: data), 41_730_000)

        // Current-month salary, expenses and transfer
        let salaryTx = try XCTUnwrap(data.transactions.first(where: { $0.kind == .income && $0.profileID == personal.id }))
        let salaryCategory = TestSupport.category(named: "Salary", kind: .income, in: data.categories)
        XCTAssertEqual(salaryTx.amount, 6_800_000)
        XCTAssertEqual(salaryTx.categoryID, salaryCategory?.id)
        XCTAssertEqual(salaryTx.title, "Salary")
        XCTAssertEqual(salaryTx.date, now)

        let decemberRange = try XCTUnwrap(PeriodCalculator.range(for: .month, containing: now, calendar: calendar))
        let decemberExpenses = data.transactions.filter { $0.kind == .expense && decemberRange.contains($0.date) }
        XCTAssertEqual(decemberExpenses.count, 8)
        XCTAssertEqual(decemberExpenses.reduce(Decimal(0)) { $0 + $1.amount }, 2_140_000)
        XCTAssertTrue(decemberExpenses.allSatisfy { $0.profileID == personal.id })
        XCTAssertEqual(Set(decemberExpenses.compactMap(\.categoryID)).count, 8)

        let transfers = data.transactions.filter { $0.kind == .transfer }
        XCTAssertEqual(transfers.count, 1)
        let transfer = try XCTUnwrap(transfers.first)
        XCTAssertEqual(transfer.amount, 500_000)
        XCTAssertEqual(transfer.profileID, personal.id)
        XCTAssertEqual(transfer.transferToProfileID, family.id)
        XCTAssertNil(transfer.categoryID)
        let transferComponents = calendar.dateComponents([.year, .month, .day], from: transfer.date)
        XCTAssertEqual(transferComponents.year, 2026)
        XCTAssertEqual(transferComponents.month, 12)
        XCTAssertEqual(transferComponents.day, 12)
        XCTAssertEqual(data.transactions.count, 19)

        // Overview summary for the current month
        let summary = WealthAnalytics.summary(period: .month, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 41_730_000)
        XCTAssertEqual(summary.income, 6_800_000)
        XCTAssertEqual(summary.expenses, 2_140_000)
        XCTAssertEqual(summary.periodChange, 4_660_000)
        XCTAssertEqual(summary.periodLabel, "this month")

        // Breakdown and insights
        let breakdown = BreakdownAnalytics.breakdown(kind: .expense, transactions: data.transactions, categories: data.categories, range: decemberRange)
        XCTAssertEqual(breakdown.total, 2_140_000)
        XCTAssertEqual(breakdown.rows.count, 8)
        XCTAssertEqual(breakdown.topRows.count, 4)
        XCTAssertEqual(breakdown.topRows.first?.name, "Housing")
        XCTAssertEqual(breakdown.othersTotal, 90_000)

        let insights = BreakdownAnalytics.expenseInsights(transactions: data.transactions, categories: data.categories, range: decemberRange, data: data, calendar: calendar)
        XCTAssertEqual(insights.topCategory?.name, "Housing")
        XCTAssertEqual(insights.previousMonthTotal, 2_430_000)
        XCTAssertEqual(insights.deltaFromPreviousMonth, -290_000)
        XCTAssertEqual(TestSupport.double(insights.averagePerDay), 2_140_000.0 / 31.0, accuracy: 0.0001)

        // Series covers every day and ends at current consolidated wealth
        let points = WealthAnalytics.series(period: .month, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 31)
        XCTAssertEqual(points.last?.balance, 41_730_000)
        XCTAssertEqual(points.first?.balance, 38_000_000 - 2_430_000 + 1_500_000)
    }

    func testDemoIsCoherentInOtherMonthsAndYears() {
        for now in [TestSupport.date(2027, 1, 10, 9, 0), TestSupport.date(2026, 6, 15, 9, 0), TestSupport.date(2026, 12, 3, 9, 0)] {
            let data = SeedData.demo(now: now, calendar: calendar)
            XCTAssertEqual(data.profiles.count, 3)
            XCTAssertEqual(data.transactions.count, 19)
            XCTAssertEqual(data.categories.count, 12)
            let consolidated = BalanceCalculator.consolidatedBalance(in: data)
            let summary = WealthAnalytics.summary(period: .month, profileID: nil, data: data, now: now, calendar: calendar)
            XCTAssertEqual(summary.totalWealth, consolidated)
            // Consolidated wealth equals openings + income - expenses.
            let income = data.transactions.filter { $0.kind == .income }.reduce(Decimal(0)) { $0 + $1.amount }
            let expenses = data.transactions.filter { $0.kind == .expense }.reduce(Decimal(0)) { $0 + $1.amount }
            XCTAssertEqual(consolidated, 38_000_000 + income - expenses)
            // All dates are in the past or today, and the salary is always today.
            XCTAssertTrue(data.transactions.allSatisfy { $0.date <= now })
            XCTAssertTrue(data.transactions.contains(where: { $0.kind == .income && $0.profileID == data.profiles[0].id && $0.date == now }))
        }
    }
}
