import XCTest
@testable import MontraDomain

final class WealthAnalyticsTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private let now = TestSupport.date(2026, 12, 17, 15, 30)

    private var personal: Profile!
    private var family: Profile!
    private var categories: [MontraDomain.Category]!
    private var salary: MontraDomain.Category!
    private var food: MontraDomain.Category!
    private var data: AppData!

    override func setUp() {
        super.setUp()
        categories = TestSupport.makeCategories()
        salary = TestSupport.category(named: "Salary", kind: .income, in: categories)
        food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 1_000)
        family = Profile(name: "Family", colorTone: .orange, openingBalance: 500)
        data = AppData(
            profiles: [personal, family],
            categories: categories,
            transactions: [
                // Previous month
                Transaction(kind: .income, amount: 1_000, date: TestSupport.date(2026, 11, 15), title: "Salary", categoryID: salary.id, profileID: personal.id),
                Transaction(kind: .expense, amount: 400, date: TestSupport.date(2026, 11, 20), title: "Food", categoryID: food.id, profileID: family.id),
                // Current month
                Transaction(kind: .income, amount: 300, date: TestSupport.date(2026, 12, 10, 9), title: "Salary", categoryID: salary.id, profileID: personal.id),
                Transaction(kind: .expense, amount: 100, date: TestSupport.date(2026, 12, 5, 9), title: "Food", categoryID: food.id, profileID: personal.id),
                Transaction(kind: .transfer, amount: 200, date: TestSupport.date(2026, 12, 12, 9), title: "Transfer", profileID: personal.id, transferToProfileID: family.id),
                Transaction(kind: .expense, amount: 50, date: TestSupport.date(2026, 12, 12, 10), title: "Food", categoryID: food.id, profileID: family.id),
            ],
            settings: AppSettings()
        )
    }

    // MARK: - Summary

    func testSummaryForAllProfilesThisMonth() {
        let summary = WealthAnalytics.summary(period: .month, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 2_250)
        XCTAssertEqual(summary.income, 300)
        XCTAssertEqual(summary.expenses, 150)
        // Transfers net to zero across all profiles.
        XCTAssertEqual(summary.periodChange, 150)
        XCTAssertEqual(summary.periodLabel, "this month")
        XCTAssertEqual(summary.net, 150)
    }

    func testSummaryForSingleProfileIncludesTransfersInPeriodChange() {
        let personalSummary = WealthAnalytics.summary(period: .month, profileID: personal.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(personalSummary.totalWealth, 2_000)
        XCTAssertEqual(personalSummary.income, 300)
        XCTAssertEqual(personalSummary.expenses, 100)
        // 300 income - 100 expense - 200 transfer out.
        XCTAssertEqual(personalSummary.periodChange, 0)
        XCTAssertEqual(personalSummary.periodLabel, "this month")

        let familySummary = WealthAnalytics.summary(period: .month, profileID: family.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(familySummary.totalWealth, 250)
        XCTAssertEqual(familySummary.income, 0)
        XCTAssertEqual(familySummary.expenses, 50)
        // -50 expense + 200 transfer in.
        XCTAssertEqual(familySummary.periodChange, 150)
    }

    func testSummaryPeriodLabelsAndYearRange() {
        let year = WealthAnalytics.summary(period: .year, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(year.periodLabel, "this year")
        XCTAssertEqual(year.income, 1_300)
        XCTAssertEqual(year.expenses, 550)
        XCTAssertEqual(year.periodChange, 750)
        XCTAssertEqual(year.totalWealth, 2_250)
    }

    func testSummaryWithUnknownProfileIsZero() {
        let summary = WealthAnalytics.summary(period: .month, profileID: UUID(), data: data, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 0)
        XCTAssertEqual(summary.income, 0)
        XCTAssertEqual(summary.expenses, 0)
        XCTAssertEqual(summary.periodChange, 0)
    }

    // MARK: - Series

    func testMonthlySeriesHasPointForEveryDayWithClosingBalances() {
        let points = WealthAnalytics.series(period: .month, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 31)
        XCTAssertEqual(points.first?.date, TestSupport.date(2026, 12, 1, 0))
        XCTAssertEqual(points.last?.date, TestSupport.date(2026, 12, 31, 0))
        XCTAssertTrue(points.allSatisfy { calendar.startOfDay(for: $0.date) == $0.date })

        // Opening 1,500 + Nov income 1,000 - Nov expense 400 = 2,100 before December activity.
        XCTAssertEqual(points[0].balance, 2_100)   // Dec 1
        XCTAssertEqual(points[3].balance, 2_100)   // Dec 4 (before Dec 5 expense)
        XCTAssertEqual(points[4].balance, 2_000)   // Dec 5: -100
        XCTAssertEqual(points[8].balance, 2_000)   // Dec 9
        XCTAssertEqual(points[9].balance, 2_300)   // Dec 10: +300
        XCTAssertEqual(points[11].balance, 2_250)  // Dec 12: -50 expense, transfer nets zero
        XCTAssertEqual(points[30].balance, 2_250)  // Dec 31

        // Last point equals current consolidated wealth.
        XCTAssertEqual(points.last?.balance, BalanceCalculator.consolidatedBalance(in: data))
    }

    func testMonthlySeriesForSingleProfile() {
        let personalPoints = WealthAnalytics.series(period: .month, profileID: personal.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(personalPoints.count, 31)
        XCTAssertEqual(personalPoints[0].balance, 2_000)   // 1,000 + 1,000 Nov salary
        XCTAssertEqual(personalPoints[4].balance, 1_900)   // -100
        XCTAssertEqual(personalPoints[9].balance, 2_200)   // +300
        XCTAssertEqual(personalPoints[11].balance, 2_000)  // -200 transfer out
        XCTAssertEqual(personalPoints[30].balance, 2_000)
        XCTAssertEqual(personalPoints.last?.balance, BalanceCalculator.balance(for: personal.id, in: data))
    }

    func testSeriesPointCountsForYear() {
        let year = WealthAnalytics.series(period: .year, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(year.count, 365)
        XCTAssertEqual(year.first?.date, TestSupport.date(2026, 1, 1, 0))
        XCTAssertEqual(year.last?.date, TestSupport.date(2026, 12, 31, 0))
        XCTAssertEqual(year.first?.balance, 1_500)
        XCTAssertEqual(year.last?.balance, 2_250)
    }

    func testSeriesWithOpeningBalanceOnlyIsFlat() {
        let empty = AppData(
            profiles: [Profile(name: "Solo", colorTone: .blue, openingBalance: 5_000)],
            categories: categories,
            transactions: [],
            settings: AppSettings()
        )
        let points = WealthAnalytics.series(period: .month, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 31)
        XCTAssertTrue(points.allSatisfy { $0.balance == 5_000 })
        let summary = WealthAnalytics.summary(period: .month, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 5_000)
        XCTAssertEqual(summary.periodChange, 0)
    }
}
