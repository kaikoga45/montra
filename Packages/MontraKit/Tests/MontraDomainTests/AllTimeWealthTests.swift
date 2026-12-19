import XCTest
@testable import MontraDomain

final class AllTimeWealthTests: XCTestCase {
    private let calendar = TestSupport.utcCalendar
    private let now = TestSupport.date(2026, 12, 17, 15, 30)

    private var personal: Profile!
    private var family: Profile!
    private var categories: [MontraDomain.Category]!
    private var data: AppData!

    override func setUp() {
        super.setUp()
        categories = TestSupport.makeCategories()
        let salary = TestSupport.category(named: "Salary", kind: .income, in: categories)
        let food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 1_000, createdAt: TestSupport.date(2026, 1, 1, 9, 0))
        family = Profile(name: "Family", colorTone: .orange, openingBalance: 500, createdAt: TestSupport.date(2026, 2, 1, 9, 0))
        data = AppData(
            profiles: [personal, family],
            categories: categories,
            transactions: [
                // November
                Transaction(kind: .income, amount: 1_000, date: TestSupport.date(2026, 11, 15, 10), title: "Salary", categoryID: salary?.id, profileID: personal.id),
                Transaction(kind: .expense, amount: 400, date: TestSupport.date(2026, 11, 20, 10), title: "Food", categoryID: food?.id, profileID: family.id),
                // December
                Transaction(kind: .income, amount: 300, date: TestSupport.date(2026, 12, 10, 9), title: "Salary", categoryID: salary?.id, profileID: personal.id),
                Transaction(kind: .expense, amount: 100, date: TestSupport.date(2026, 12, 5, 9), title: "Food", categoryID: food?.id, profileID: personal.id),
                Transaction(kind: .transfer, amount: 200, date: TestSupport.date(2026, 12, 12, 9), title: "Transfer", profileID: personal.id, transferToProfileID: family.id),
                Transaction(kind: .expense, amount: 50, date: TestSupport.date(2026, 12, 12, 10), title: "Food", categoryID: food?.id, profileID: family.id),
            ],
            settings: AppSettings()
        )
    }

    // MARK: - Summary

    func testAllTimeSummaryForAllProfilesEqualsIncomeMinusExpenses() {
        let summary = WealthAnalytics.summary(period: .allTime, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 2_250)
        XCTAssertEqual(summary.totalWealth, 1_000 + 500 + 1_300 - 550)
        XCTAssertEqual(summary.income, 1_300)
        XCTAssertEqual(summary.expenses, 550)
        // totalWealth - sum of opening balances (1,500).
        XCTAssertEqual(summary.periodChange, 750)
        XCTAssertEqual(summary.periodChange, summary.income - summary.expenses)
        XCTAssertEqual(summary.periodLabel, "since opening")
        XCTAssertEqual(summary.net, 750)
    }

    func testAllTimeSummaryForSingleProfileIncludesTransfersSinceOpening() {
        let personalSummary = WealthAnalytics.summary(period: .allTime, profileID: personal.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(personalSummary.totalWealth, 2_000)
        XCTAssertEqual(personalSummary.income, 1_300)
        XCTAssertEqual(personalSummary.expenses, 100)
        // 2,000 - opening 1,000; equals 1,300 - 100 - 200 transfer out.
        XCTAssertEqual(personalSummary.periodChange, 1_000)
        XCTAssertEqual(personalSummary.periodChange, personalSummary.income - personalSummary.expenses - 200)
        XCTAssertEqual(personalSummary.periodLabel, "since opening")

        let familySummary = WealthAnalytics.summary(period: .allTime, profileID: family.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(familySummary.totalWealth, 250)
        XCTAssertEqual(familySummary.income, 0)
        XCTAssertEqual(familySummary.expenses, 450)
        // 250 - opening 500 = -250; equals -450 expenses + 200 transfer in.
        XCTAssertEqual(familySummary.periodChange, -250)
        XCTAssertEqual(familySummary.periodChange, familySummary.income - familySummary.expenses + 200)
        XCTAssertEqual(familySummary.periodLabel, "since opening")
    }

    func testAllTimeSummaryForProfileWithOpeningOnlyIsZeroChange() {
        let solo = Profile(name: "Solo", colorTone: .green, openingBalance: 5_000, createdAt: TestSupport.date(2026, 12, 1, 9, 0))
        let openingOnly = AppData(profiles: [solo], categories: [], transactions: [], settings: AppSettings())
        let summary = WealthAnalytics.summary(period: .allTime, profileID: nil, data: openingOnly, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 5_000)
        XCTAssertEqual(summary.periodChange, 0)
        XCTAssertEqual(summary.income, 0)
        XCTAssertEqual(summary.expenses, 0)
        XCTAssertEqual(summary.periodLabel, "since opening")
    }

    func testAllTimeSummaryForUnknownProfileIsZero() {
        let summary = WealthAnalytics.summary(period: .allTime, profileID: UUID(), data: data, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 0)
        XCTAssertEqual(summary.periodChange, 0)
        XCTAssertEqual(summary.income, 0)
        XCTAssertEqual(summary.expenses, 0)
        XCTAssertEqual(summary.periodLabel, "since opening")
    }

    // MARK: - Series

    func testAllTimeSeriesCoversEarliestActivityThroughTodayForAllProfiles() {
        // Earliest activity is Personal.createdAt (Jan 1, 2026): 351 days through Dec 17, 2026.
        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 351)
        XCTAssertEqual(points.first?.date, TestSupport.date(2026, 1, 1, 0, 0))
        XCTAssertEqual(points.last?.date, TestSupport.date(2026, 12, 17, 0, 0))
        XCTAssertEqual(points.last?.date, calendar.startOfDay(for: now))
        XCTAssertTrue(points.allSatisfy { calendar.startOfDay(for: $0.date) == $0.date })
        let dates = points.map(\.date)
        XCTAssertEqual(dates, dates.sorted())
        XCTAssertEqual(Set(dates).count, dates.count, "One point per day")

        // Opening balances before any transaction.
        XCTAssertEqual(points[0].balance, 1_500)
        XCTAssertEqual(points[317].balance, 1_500)  // Nov 14
        // Nov 15: +1,000 income.
        XCTAssertEqual(points[318].date, TestSupport.date(2026, 11, 15, 0, 0))
        XCTAssertEqual(points[318].balance, 2_500)
        // Nov 20: -400 expense.
        XCTAssertEqual(points[323].date, TestSupport.date(2026, 11, 20, 0, 0))
        XCTAssertEqual(points[323].balance, 2_100)
        XCTAssertEqual(points[337].balance, 2_100)  // Dec 4
        // Dec 5: -100 expense.
        XCTAssertEqual(points[338].date, TestSupport.date(2026, 12, 5, 0, 0))
        XCTAssertEqual(points[338].balance, 2_000)
        // Dec 10: +300 income.
        XCTAssertEqual(points[343].date, TestSupport.date(2026, 12, 10, 0, 0))
        XCTAssertEqual(points[343].balance, 2_300)
        // Dec 12: -50 expense and a 200 transfer (nets to zero across all profiles).
        XCTAssertEqual(points[345].date, TestSupport.date(2026, 12, 12, 0, 0))
        XCTAssertEqual(points[345].balance, 2_250)
        // Last point equals current total wealth.
        XCTAssertEqual(points.last?.balance, 2_250)
        XCTAssertEqual(points.last?.balance, BalanceCalculator.consolidatedBalance(in: data))
    }

    func testAllTimeSeriesForSingleProfileUsesScopedActivityAndEffects() {
        // Personal: earliest activity is its own createdAt (Jan 1, 2026) -> 351 points.
        let personalPoints = WealthAnalytics.series(period: .allTime, profileID: personal.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(personalPoints.count, 351)
        XCTAssertEqual(personalPoints.first?.date, TestSupport.date(2026, 1, 1, 0, 0))
        XCTAssertEqual(personalPoints[0].balance, 1_000)
        XCTAssertEqual(personalPoints[318].balance, 2_000)  // Nov 15: +1,000
        XCTAssertEqual(personalPoints[323].balance, 2_000)  // Family's Nov 20 expense ignored
        XCTAssertEqual(personalPoints[338].balance, 1_900)  // Dec 5: -100
        XCTAssertEqual(personalPoints[343].balance, 2_200)  // Dec 10: +300
        XCTAssertEqual(personalPoints[345].balance, 2_000)  // Dec 12: -200 transfer out
        XCTAssertEqual(personalPoints.last?.date, TestSupport.date(2026, 12, 17, 0, 0))
        XCTAssertEqual(personalPoints.last?.balance, 2_000)
        XCTAssertEqual(personalPoints.last?.balance, BalanceCalculator.balance(for: personal.id, in: data))

        // Family: earliest in-scope activity is its own createdAt (Feb 1, 2026) -> 320 days
        // (Feb 1 through Dec 17 inclusive). Other profiles' earlier January activity is ignored.
        let familyPoints = WealthAnalytics.series(period: .allTime, profileID: family.id, data: data, now: now, calendar: calendar)
        XCTAssertEqual(familyPoints.count, 320)
        XCTAssertEqual(familyPoints.first?.date, TestSupport.date(2026, 2, 1, 0, 0))
        XCTAssertEqual(familyPoints[0].balance, 500)
        XCTAssertFalse(familyPoints.contains(where: { $0.date == TestSupport.date(2026, 1, 1, 0, 0) }))
        // Feb 1 is index 0, so Nov 20 (day 324 of the year) is index 292 and Dec 12 is 314.
        XCTAssertEqual(familyPoints[291].balance, 500)
        XCTAssertEqual(familyPoints[292].date, TestSupport.date(2026, 11, 20, 0, 0))
        XCTAssertEqual(familyPoints[292].balance, 100)
        XCTAssertEqual(familyPoints[313].balance, 100)
        XCTAssertEqual(familyPoints[314].date, TestSupport.date(2026, 12, 12, 0, 0))
        XCTAssertEqual(familyPoints[314].balance, 250) // -50 expense + 200 transfer in
        XCTAssertEqual(familyPoints.last?.date, TestSupport.date(2026, 12, 17, 0, 0))
        XCTAssertEqual(familyPoints.last?.balance, 250)
        XCTAssertEqual(familyPoints.last?.balance, BalanceCalculator.balance(for: family.id, in: data))
    }

    func testAllTimeSeriesStartsAtEarliestTransactionWhenBeforeProfileCreation() {
        let salary = TestSupport.category(named: "Salary", kind: .income, in: categories)
        let profile = Profile(name: "Late", colorTone: .blue, openingBalance: 500, createdAt: TestSupport.date(2026, 12, 10, 8, 0))
        let data = AppData(
            profiles: [profile],
            categories: categories,
            transactions: [
                Transaction(kind: .income, amount: 200, date: TestSupport.date(2026, 11, 1, 10), title: "Salary", categoryID: salary?.id, profileID: profile.id),
            ],
            settings: AppSettings()
        )

        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: data, now: now, calendar: calendar)
        // Nov 1 through Dec 17 inclusive = 30 + 17 = 47 days.
        XCTAssertEqual(points.count, 47)
        XCTAssertEqual(points.first?.date, TestSupport.date(2026, 11, 1, 0, 0))
        XCTAssertEqual(points.last?.date, TestSupport.date(2026, 12, 17, 0, 0))
        // Opening 500 + 200 income dated on the first day.
        XCTAssertTrue(points.allSatisfy { $0.balance == 700 })
        XCTAssertEqual(points.last?.balance, 700)

        let summary = WealthAnalytics.summary(period: .allTime, profileID: nil, data: data, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 700)
        XCTAssertEqual(summary.periodChange, 200)
        XCTAssertEqual(summary.income, 200)
        XCTAssertEqual(summary.expenses, 0)
    }

    func testAllTimeSeriesStartsAtProfileCreationWhenEarlierThanTransactions() {
        let food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        let profile = Profile(name: "Early", colorTone: .orange, openingBalance: 500, createdAt: TestSupport.date(2026, 12, 10, 8, 0))
        let data = AppData(
            profiles: [profile],
            categories: categories,
            transactions: [
                Transaction(kind: .expense, amount: 100, date: TestSupport.date(2026, 12, 12, 9), title: "Food", categoryID: food?.id, profileID: profile.id),
            ],
            settings: AppSettings()
        )

        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: data, now: now, calendar: calendar)
        // Dec 10 through Dec 17 inclusive = 8 days.
        XCTAssertEqual(points.count, 8)
        XCTAssertEqual(points.map(\.date), [
            TestSupport.date(2026, 12, 10, 0, 0),
            TestSupport.date(2026, 12, 11, 0, 0),
            TestSupport.date(2026, 12, 12, 0, 0),
            TestSupport.date(2026, 12, 13, 0, 0),
            TestSupport.date(2026, 12, 14, 0, 0),
            TestSupport.date(2026, 12, 15, 0, 0),
            TestSupport.date(2026, 12, 16, 0, 0),
            TestSupport.date(2026, 12, 17, 0, 0),
        ])
        XCTAssertEqual(points[0].balance, 500)
        XCTAssertEqual(points[1].balance, 500)
        XCTAssertEqual(points[2].balance, 400)
        XCTAssertEqual(points.last?.balance, 400)
    }

    func testAllTimeSeriesForProfileWithoutTransactionsIsFlatFromCreation() {
        let solo = Profile(name: "Solo", colorTone: .green, openingBalance: 5_000, createdAt: TestSupport.date(2026, 12, 1, 9, 0))
        let openingOnly = AppData(profiles: [solo], categories: [], transactions: [], settings: AppSettings())

        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: openingOnly, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 17) // Dec 1 through Dec 17 inclusive
        XCTAssertEqual(points.first?.date, TestSupport.date(2026, 12, 1, 0, 0))
        XCTAssertEqual(points.last?.date, TestSupport.date(2026, 12, 17, 0, 0))
        XCTAssertTrue(points.allSatisfy { $0.balance == 5_000 })

        let scoped = WealthAnalytics.series(period: .allTime, profileID: solo.id, data: openingOnly, now: now, calendar: calendar)
        XCTAssertEqual(scoped.count, 17)
        XCTAssertTrue(scoped.allSatisfy { $0.balance == 5_000 })
    }

    func testAllTimeSeriesAndSummaryHandleEmptyDataGracefully() {
        let empty = AppData(profiles: [], categories: [], transactions: [], settings: AppSettings())

        let summary = WealthAnalytics.summary(period: .allTime, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(summary.totalWealth, 0)
        XCTAssertEqual(summary.periodChange, 0)
        XCTAssertEqual(summary.income, 0)
        XCTAssertEqual(summary.expenses, 0)
        XCTAssertEqual(summary.periodLabel, "since opening")

        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 1)
        XCTAssertEqual(points.first?.date, calendar.startOfDay(for: now))
        XCTAssertEqual(points.first?.balance, 0)
        XCTAssertEqual(points.last?.date, TestSupport.date(2026, 12, 17, 0, 0))

        // Unknown profile scope is equally safe.
        let unknown = WealthAnalytics.series(period: .allTime, profileID: UUID(), data: empty, now: now, calendar: calendar)
        XCTAssertEqual(unknown.count, 1)
        XCTAssertEqual(unknown.first?.balance, 0)

        // Month and Year keep their fixed-length series without profiles.
        let month = WealthAnalytics.series(period: .month, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(month.count, 31)
        XCTAssertTrue(month.allSatisfy { $0.balance == 0 })
        let year = WealthAnalytics.series(period: .year, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(year.count, 365)
        XCTAssertTrue(year.allSatisfy { $0.balance == 0 })

        let monthSummary = WealthAnalytics.summary(period: .month, profileID: nil, data: empty, now: now, calendar: calendar)
        XCTAssertEqual(monthSummary.totalWealth, 0)
        XCTAssertEqual(monthSummary.periodChange, 0)
        XCTAssertEqual(monthSummary.periodLabel, "this month")
    }

    func testAllTimeSeriesWhenEarliestActivityIsInTheFutureUsesSinglePointToday() {
        let futureProfile = Profile(name: "Future", colorTone: .blue, openingBalance: 250, createdAt: TestSupport.date(2027, 1, 5, 9, 0))
        let futureData = AppData(profiles: [futureProfile], categories: [], transactions: [], settings: AppSettings())
        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: futureData, now: now, calendar: calendar)
        XCTAssertEqual(points.count, 1)
        XCTAssertEqual(points.first?.date, TestSupport.date(2026, 12, 17, 0, 0))
        XCTAssertEqual(points.first?.balance, 250)
    }

    // MARK: - Seed data

    func testDemoAllTimeSummaryAndSeriesAreConsistent() throws {
        let demoNow = TestSupport.date(2026, 12, 17, 15, 0)
        let demo = SeedData.demo(now: demoNow, calendar: calendar)
        let summary = WealthAnalytics.summary(period: .allTime, profileID: nil, data: demo, now: demoNow, calendar: calendar)
        XCTAssertEqual(summary.periodLabel, "since opening")
        XCTAssertEqual(summary.totalWealth, 41_730_000)
        XCTAssertEqual(summary.income, 8_300_000)
        XCTAssertEqual(summary.expenses, 4_570_000)
        XCTAssertEqual(summary.periodChange, 3_730_000)
        XCTAssertEqual(summary.periodChange, summary.totalWealth - 38_000_000)
        XCTAssertEqual(summary.periodChange, summary.income - summary.expenses)

        let personal = try XCTUnwrap(demo.profiles.first(where: { $0.name == "Personal" }))
        let personalSummary = WealthAnalytics.summary(period: .allTime, profileID: personal.id, data: demo, now: demoNow, calendar: calendar)
        XCTAssertEqual(personalSummary.totalWealth, 27_420_000)
        XCTAssertEqual(personalSummary.periodChange, 2_420_000) // 27,420,000 - 25,000,000
        XCTAssertEqual(personalSummary.income, 6_800_000)
        XCTAssertEqual(personalSummary.expenses, 3_880_000) // 2,140,000 + 1,740,000 previous month
        XCTAssertEqual(personalSummary.periodChange, personalSummary.income - personalSummary.expenses - 500_000)

        let points = WealthAnalytics.series(period: .allTime, profileID: nil, data: demo, now: demoNow, calendar: calendar)
        let earliestCreatedAt = try XCTUnwrap(demo.profiles.map(\.createdAt).min())
        XCTAssertEqual(points.first?.date, calendar.startOfDay(for: earliestCreatedAt))
        XCTAssertEqual(points.last?.date, calendar.startOfDay(for: demoNow))
        XCTAssertEqual(points.last?.balance, 41_730_000)
        let expectedDays = (calendar.dateComponents([.day], from: calendar.startOfDay(for: earliestCreatedAt), to: calendar.startOfDay(for: demoNow)).day ?? 0) + 1
        XCTAssertEqual(points.count, expectedDays)
    }
}
