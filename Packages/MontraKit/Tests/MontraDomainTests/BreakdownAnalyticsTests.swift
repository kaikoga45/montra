import XCTest
@testable import MontraDomain

final class BreakdownAnalyticsTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private var categories: [MontraDomain.Category]!
    private var personal: Profile!
    private var family: Profile!
    private var data: AppData!
    private var decemberRange: DateRange!

    override func setUp() {
        super.setUp()
        categories = TestSupport.makeCategories()
        personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 0)
        family = Profile(name: "Family", colorTone: .orange, openingBalance: 0)
        decemberRange = PeriodCalculator.range(for: .month, containing: TestSupport.date(2026, 12, 17), calendar: calendar)

        var transactions: [Transaction] = []
        let currentMonthAmounts: [(String, Decimal)] = [
            ("Housing", 1_450_000),
            ("Food", 420_000),
            ("Transport", 180_000),
            ("Shopping", 40_000),
            ("Utilities", 20_000),
            ("Entertainment", 12_000),
            ("Health", 10_000),
            ("Education", 8_000),
        ]
        for (offset, entry) in currentMonthAmounts.enumerated() {
            guard let category = TestSupport.category(named: entry.0, kind: .expense, in: categories) else { continue }
            transactions.append(
                Transaction(
                    kind: .expense,
                    amount: entry.1,
                    date: TestSupport.date(2026, 12, min(28, offset + 1), 10),
                    title: category.name,
                    details: "",
                    categoryID: category.id,
                    profileID: personal.id
                )
            )
        }
        if let salary = TestSupport.category(named: "Salary", kind: .income, in: categories) {
            transactions.append(
                Transaction(kind: .income, amount: 6_800_000, date: TestSupport.date(2026, 12, 17, 9), title: "Salary", categoryID: salary.id, profileID: personal.id)
            )
        }
        // Transfer must never appear in income or expense breakdowns.
        transactions.append(
            Transaction(kind: .transfer, amount: 500_000, date: TestSupport.date(2026, 12, 12, 9), title: "Transfer", profileID: personal.id, transferToProfileID: family.id)
        )
        // Previous month expenses summing 1,500,000 for insights comparison.
        if let housing = TestSupport.category(named: "Housing", kind: .expense, in: categories) {
            transactions.append(Transaction(kind: .expense, amount: 1_000_000, date: TestSupport.date(2026, 11, 5), title: "Housing", categoryID: housing.id, profileID: personal.id))
        }
        if let food = TestSupport.category(named: "Food", kind: .expense, in: categories) {
            transactions.append(Transaction(kind: .expense, amount: 500_000, date: TestSupport.date(2026, 11, 9), title: "Food", categoryID: food.id, profileID: family.id))
        }
        // Transaction outside every tested range.
        if let food = TestSupport.category(named: "Food", kind: .expense, in: categories) {
            transactions.append(Transaction(kind: .expense, amount: 77_000, date: TestSupport.date(2025, 6, 1), title: "Food", categoryID: food.id, profileID: personal.id))
        }

        data = AppData(profiles: [personal, family], categories: categories, transactions: transactions, settings: AppSettings())
    }

    // MARK: - Breakdown

    func testExpenseBreakdownFullRange() {
        let breakdown = BreakdownAnalytics.breakdown(
            kind: .expense,
            transactions: data.transactions,
            categories: categories,
            range: decemberRange
        )
        XCTAssertEqual(breakdown.total, 2_140_000)
        XCTAssertEqual(breakdown.allRows.count, 8)
        XCTAssertEqual(breakdown.rows, breakdown.allRows)
        XCTAssertFalse(breakdown.filteredBySearch)
        XCTAssertEqual(breakdown.searchText, "")
        XCTAssertEqual(breakdown.rows.map(\.name), [
            "Housing", "Food", "Transport", "Shopping", "Utilities", "Entertainment", "Health", "Education",
        ])

        let housing = breakdown.rows[0]
        XCTAssertEqual(housing.name, "Housing")
        XCTAssertEqual(housing.id, TestSupport.category(named: "Housing", kind: .expense, in: categories)?.id)
        XCTAssertEqual(housing.amount, 1_450_000)
        XCTAssertEqual(housing.transactionCount, 1)
        XCTAssertEqual(housing.tone, .red)
        XCTAssertEqual(housing.share, 1_450_000.0 / 2_140_000.0, accuracy: 1e-9)

        // Deterministic category tones.
        XCTAssertEqual(breakdown.rows[1].tone, .orange) // Food
        XCTAssertEqual(breakdown.rows[2].tone, .blue)   // Transport
        XCTAssertEqual(breakdown.rows[3].tone, .pink)   // Shopping
        XCTAssertEqual(breakdown.rows[6].tone, .green)  // Health

        let shareSum = breakdown.rows.reduce(0.0) { $0 + $1.share }
        XCTAssertEqual(shareSum, 1.0, accuracy: 1e-9)
    }

    func testTopRowsAggregateOtherBeyondThreeCategories() {
        let breakdown = BreakdownAnalytics.breakdown(
            kind: .expense,
            transactions: data.transactions,
            categories: categories,
            range: decemberRange
        )
        XCTAssertEqual(breakdown.topRows.count, 4)
        XCTAssertEqual(breakdown.topRows.prefix(3).map(\.name), ["Housing", "Food", "Transport"])
        guard let other = breakdown.topRows.last else { return XCTFail("Missing Other row") }
        XCTAssertEqual(other.name, "Other")
        XCTAssertNil(other.id)
        XCTAssertEqual(other.amount, 40_000 + 20_000 + 12_000 + 10_000 + 8_000)
        XCTAssertEqual(other.amount, 90_000)
        XCTAssertEqual(other.transactionCount, 5)
        XCTAssertEqual(other.share, 90_000.0 / 2_140_000.0, accuracy: 1e-9)
        XCTAssertEqual(breakdown.othersTotal, 90_000)

        let topShareSum = breakdown.topRows.reduce(0.0) { $0 + $1.share }
        XCTAssertEqual(topShareSum, 1.0, accuracy: 1e-9)
    }

    func testThreeOrFewerCategoriesHaveNoOtherRow() {
        let food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        let housing = TestSupport.category(named: "Housing", kind: .expense, in: categories)
        let transactions = [
            Transaction(kind: .expense, amount: 300, date: TestSupport.date(2026, 12, 2), title: "Food", categoryID: food?.id, profileID: personal.id),
            Transaction(kind: .expense, amount: 100, date: TestSupport.date(2026, 12, 3), title: "Housing", categoryID: housing?.id, profileID: personal.id),
        ]
        let breakdown = BreakdownAnalytics.breakdown(kind: .expense, transactions: transactions, categories: categories, range: nil)
        XCTAssertEqual(breakdown.rows.count, 2)
        XCTAssertEqual(breakdown.topRows, breakdown.rows)
        XCTAssertEqual(breakdown.othersTotal, 0)
        XCTAssertFalse(breakdown.topRows.contains(where: { $0.name == "Other" }))
    }

    func testSearchFiltersOnlyRowsWhileSummaryTotalsStayUnfiltered() {
        let filtered = BreakdownAnalytics.breakdown(
            kind: .expense,
            transactions: data.transactions,
            categories: categories,
            range: decemberRange,
            searchText: "foo"
        )
        XCTAssertTrue(filtered.filteredBySearch)
        XCTAssertEqual(filtered.searchText, "foo")
        XCTAssertEqual(filtered.rows.map(\.name), ["Food"])
        XCTAssertEqual(filtered.rows.first?.amount, 420_000)
        XCTAssertEqual(filtered.allRows.count, 8)
        XCTAssertEqual(filtered.total, 2_140_000)
        XCTAssertEqual(filtered.topRows.count, 4)
        XCTAssertEqual(filtered.topRows.map(\.name), ["Housing", "Food", "Transport", "Other"])
        XCTAssertEqual(filtered.othersTotal, 90_000)
    }

    func testSearchWithNoMatchesKeepsTotalsAndReturnsNoRows() {
        let filtered = BreakdownAnalytics.breakdown(
            kind: .expense,
            transactions: data.transactions,
            categories: categories,
            range: decemberRange,
            searchText: "xyzqq"
        )
        XCTAssertTrue(filtered.filteredBySearch)
        XCTAssertTrue(filtered.rows.isEmpty)
        XCTAssertEqual(filtered.allRows.count, 8)
        XCTAssertEqual(filtered.total, 2_140_000)
        XCTAssertEqual(filtered.topRows.count, 4)
        XCTAssertEqual(filtered.othersTotal, 90_000)
    }

    func testSearchIsCaseAndDiacriticInsensitiveAndTrimmed() {
        let cafe = MontraDomain.Category(name: "Café", kind: .expense, isSystem: false)
        var allCategories = categories ?? []
        allCategories.append(cafe)
        let tx = Transaction(kind: .expense, amount: 1_000, date: TestSupport.date(2026, 12, 4), title: "Coffee", categoryID: cafe.id, profileID: personal.id)
        let result = BreakdownAnalytics.breakdown(
            kind: .expense,
            transactions: [tx],
            categories: allCategories,
            range: decemberRange,
            searchText: "  CAFE "
        )
        XCTAssertEqual(result.rows.map(\.name), ["Café"])
        XCTAssertEqual(result.searchText, "CAFE")
        XCTAssertEqual(result.total, 1_000)
    }

    func testIncomeBreakdownExcludesTransfersAndExpenses() {
        let breakdown = BreakdownAnalytics.incomeBreakdown(transactions: data.transactions, categories: categories, range: decemberRange)
        XCTAssertEqual(breakdown.total, 6_800_000)
        XCTAssertEqual(breakdown.rows.count, 1)
        XCTAssertEqual(breakdown.rows.first?.name, "Salary")
        XCTAssertEqual(breakdown.rows.first?.tone, .green)
        XCTAssertEqual(breakdown.rows.first?.transactionCount, 1)
        XCTAssertEqual(breakdown.rows.first?.share, 1.0)

        // Without a range only the income transaction is ever considered.
        let allTime = BreakdownAnalytics.breakdown(kind: .income, transactions: data.transactions, categories: categories, range: nil)
        XCTAssertEqual(allTime.total, 6_800_000)
        XCTAssertEqual(allTime.rows.count, 1)
    }

    func testUnknownAndMissingCategoriesFallBackToUncategorized() {
        let uncategorized = categories.first(where: { $0.kind == .expense && $0.name == "Uncategorized" && $0.isSystem })
        let orphan = Transaction(kind: .expense, amount: 500, date: TestSupport.date(2026, 12, 5), title: "Mystery", categoryID: UUID(), profileID: personal.id)
        let nilCategory = Transaction(kind: .expense, amount: 250, date: TestSupport.date(2026, 12, 6), title: "Other", categoryID: nil, profileID: personal.id)
        let result = BreakdownAnalytics.breakdown(kind: .expense, transactions: [orphan, nilCategory], categories: categories, range: nil)
        XCTAssertEqual(result.total, 750)
        XCTAssertEqual(result.rows.count, 1)
        XCTAssertEqual(result.rows.first?.name, "Uncategorized")
        XCTAssertEqual(result.rows.first?.id, uncategorized?.id)
        XCTAssertEqual(result.rows.first?.transactionCount, 2)
        XCTAssertEqual(result.rows.first?.amount, 750)
    }

    func testRangeExcludesTransactionsOutsideBounds() {
        let novemberRange = PeriodCalculator.previousMonthRange(containing: decemberRange.start, calendar: calendar)
        let november = BreakdownAnalytics.breakdown(kind: .expense, transactions: data.transactions, categories: categories, range: novemberRange)
        XCTAssertEqual(november.total, 1_500_000)
        XCTAssertEqual(november.rows.map(\.name), ["Housing", "Food"])

        let emptyRange = DateRange(start: TestSupport.date(2024, 1, 1), end: TestSupport.date(2024, 1, 31, 23, 59))
        let empty = BreakdownAnalytics.breakdown(kind: .expense, transactions: data.transactions, categories: categories, range: emptyRange)
        XCTAssertEqual(empty.total, 0)
        XCTAssertTrue(empty.rows.isEmpty)
        XCTAssertTrue(empty.topRows.isEmpty)
        XCTAssertEqual(empty.othersTotal, 0)
        XCTAssertEqual(empty.filteredBySearch, false)
    }

    // MARK: - Expense insights

    func testExpenseInsightsForDecemberAgainstNovember() {
        let insights = BreakdownAnalytics.expenseInsights(
            transactions: data.transactions,
            categories: categories,
            range: decemberRange,
            data: data,
            calendar: calendar
        )
        XCTAssertEqual(insights.topCategory?.name, "Housing")
        XCTAssertEqual(insights.topCategory?.amount, 1_450_000)
        XCTAssertEqual(insights.previousMonthTotal, 1_500_000)
        XCTAssertEqual(insights.deltaFromPreviousMonth, 640_000)
        XCTAssertEqual(TestSupport.double(insights.averagePerDay), 2_140_000.0 / 31.0, accuracy: 0.0001)
    }

    func testExpenseInsightsAverageUsesInclusiveDayCountOfRange() {
        let thirtyDayRange = DateRange(
            start: TestSupport.date(2026, 12, 1, 0, 0),
            end: TestSupport.date(2026, 12, 30, 23, 59)
        )
        let insights = BreakdownAnalytics.expenseInsights(
            transactions: data.transactions,
            categories: categories,
            range: thirtyDayRange,
            data: data,
            calendar: calendar
        )
        // All December expenses are dated on or before Dec 28.
        XCTAssertEqual(TestSupport.double(insights.averagePerDay), 2_140_000.0 / 30.0, accuracy: 0.0001)
        XCTAssertEqual(insights.previousMonthTotal, 1_500_000)
        XCTAssertEqual(insights.deltaFromPreviousMonth, 640_000)
    }

    func testExpenseInsightsForJanuaryComparesAgainstDecember() throws {
        let januaryRange = try XCTUnwrap(PeriodCalculator.range(for: .month, containing: TestSupport.date(2027, 1, 15), calendar: calendar))
        let insights = BreakdownAnalytics.expenseInsights(
            transactions: data.transactions,
            categories: categories,
            range: januaryRange,
            data: data,
            calendar: calendar
        )
        XCTAssertNil(insights.topCategory)
        XCTAssertEqual(insights.averagePerDay, 0)
        XCTAssertEqual(insights.previousMonthTotal, 2_140_000)
        XCTAssertEqual(insights.deltaFromPreviousMonth, -2_140_000)
    }

    func testExpenseInsightsWithNoPreviousMonthData() throws {
        let range = try XCTUnwrap(PeriodCalculator.range(for: .month, containing: TestSupport.date(2026, 11, 15), calendar: calendar))
        let insights = BreakdownAnalytics.expenseInsights(
            transactions: data.transactions,
            categories: categories,
            range: range,
            data: data,
            calendar: calendar
        )
        XCTAssertEqual(insights.topCategory?.name, "Housing")
        XCTAssertEqual(insights.previousMonthTotal, 0)
        XCTAssertEqual(insights.deltaFromPreviousMonth, 1_500_000)
    }
}
