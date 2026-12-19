import Foundation

/// Default categories and the coordinated demo data set used for previews and `-demo` launches.
public enum SeedData {

    // MARK: - Default categories

    /// Default categories: expense categories Food, Housing, Transport, Shopping, Utilities,
    /// Entertainment, Health, Education; income categories Salary, Freelance; and system
    /// Uncategorized categories for both kinds. A fresh set with new ids is returned on each call.
    public static var defaultCategories: [Category] {
        var categories: [Category] = []
        for name in ["Food", "Housing", "Transport", "Shopping", "Utilities", "Entertainment", "Health", "Education"] {
            categories.append(Category(name: name, kind: .expense))
        }
        categories.append(Category(name: "Uncategorized", kind: .expense, isSystem: true))
        for name in ["Salary", "Freelance"] {
            categories.append(Category(name: name, kind: .income))
        }
        categories.append(Category(name: "Uncategorized", kind: .income, isSystem: true))
        return categories
    }

    // MARK: - Demo data

    /// Builds the demo data set relative to `now`:
    /// - Profiles: Personal (blue, opening 25,000,000), Family (orange, 8,000,000),
    ///   Business (purple, 5,000,000).
    /// - Current month: Salary 6,800,000 today on Personal; eight expenses across all expense
    ///   categories totaling 2,140,000 on Personal; transfer 500,000 Personal -> Family on the most
    ///   recent December 12 (Dec 12 of `now`'s year when `now` is in December and on/after the 12th).
    /// - Previous month: expenses totaling 2,430,000 spread across the three profiles, plus a
    ///   Freelance income of 1,500,000 on Business, so the demo insights compare against a real
    ///   previous month (`deltaFromPreviousMonth == -290,000` for the current month).
    /// Every total and balance is derived from these records.
    public static func demo(now: Date = Date(), calendar: Calendar = .current) -> AppData {
        let categories = defaultCategories
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? calendar.startOfDay(for: now)
        let profileCreatedAt = calendar.date(byAdding: .day, value: -120, to: now) ?? now

        let personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 25_000_000, createdAt: profileCreatedAt)
        let family = Profile(name: "Family", colorTone: .orange, openingBalance: 8_000_000, createdAt: profileCreatedAt)
        let business = Profile(name: "Business", colorTone: .purple, openingBalance: 5_000_000, createdAt: profileCreatedAt)
        let profiles = [personal, family, business]

        func category(_ name: String, _ kind: CategoryKind) -> Category? {
            categories.first(where: { $0.name == name && $0.kind == kind })
        }

        func currentMonthDate(daysAgo: Int) -> Date {
            let candidate = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            return candidate < monthStart ? monthStart : candidate
        }

        let previousMonthRange = PeriodCalculator.previousMonthRange(containing: now, calendar: calendar)
        func previousMonthDate(day: Int) -> Date {
            let start = calendar.startOfDay(for: previousMonthRange.start)
            let offset = max(0, day - 1)
            var candidate = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            if candidate > previousMonthRange.end { candidate = start }
            return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: candidate) ?? candidate
        }

        // Most recent December 12 that is not in the future.
        func transferDate() -> Date {
            var components = DateComponents()
            components.year = calendar.component(.year, from: now)
            components.month = 12
            components.day = 12
            components.hour = 9
            components.minute = 0
            components.second = 0
            if let candidate = calendar.date(from: components), candidate <= now {
                return candidate
            }
            components.year = (components.year ?? 2000) - 1
            return calendar.date(from: components) ?? now
        }

        var transactions: [Transaction] = []

        func addExpense(
            categoryName: String,
            amount: Decimal,
            date: Date,
            details: String,
            profile: Profile
        ) {
            guard let category = category(categoryName, .expense) else { return }
            transactions.append(
                Transaction(
                    kind: .expense,
                    amount: amount,
                    date: date,
                    title: category.name,
                    details: details,
                    categoryID: category.id,
                    profileID: profile.id,
                    createdAt: date
                )
            )
        }

        // Current month — Personal salary, expenses (sum 2,140,000) and transfer to Family.
        if let salary = category("Salary", .income) {
            transactions.append(
                Transaction(
                    kind: .income,
                    amount: 6_800_000,
                    date: now,
                    title: salary.name,
                    details: "Monthly salary",
                    categoryID: salary.id,
                    profileID: personal.id,
                    createdAt: now
                )
            )
        }

        addExpense(categoryName: "Housing", amount: 1_450_000, date: currentMonthDate(daysAgo: 10), details: "Monthly rent", profile: personal)
        addExpense(categoryName: "Food", amount: 420_000, date: currentMonthDate(daysAgo: 2), details: "Weekly groceries", profile: personal)
        addExpense(categoryName: "Transport", amount: 180_000, date: currentMonthDate(daysAgo: 4), details: "Commute and fuel", profile: personal)
        addExpense(categoryName: "Shopping", amount: 40_000, date: currentMonthDate(daysAgo: 6), details: "Household supplies", profile: personal)
        addExpense(categoryName: "Utilities", amount: 20_000, date: currentMonthDate(daysAgo: 8), details: "Electricity and water", profile: personal)
        addExpense(categoryName: "Entertainment", amount: 12_000, date: currentMonthDate(daysAgo: 3), details: "Streaming subscription", profile: personal)
        addExpense(categoryName: "Health", amount: 10_000, date: currentMonthDate(daysAgo: 5), details: "Pharmacy", profile: personal)
        addExpense(categoryName: "Education", amount: 8_000, date: currentMonthDate(daysAgo: 7), details: "Online course", profile: personal)

        let transferOn = transferDate()
        transactions.append(
            Transaction(
                kind: .transfer,
                amount: 500_000,
                date: transferOn,
                title: "Transfer",
                details: "Monthly support",
                categoryID: nil,
                profileID: personal.id,
                transferToProfileID: family.id,
                createdAt: transferOn
            )
        )

        // Previous month — expenses summing 2,430,000 across profiles, plus Business freelance income.
        addExpense(categoryName: "Housing", amount: 1_500_000, date: previousMonthDate(day: 3), details: "Monthly rent", profile: personal)
        addExpense(categoryName: "Food", amount: 500_000, date: previousMonthDate(day: 7), details: "Groceries", profile: family)
        addExpense(categoryName: "Transport", amount: 200_000, date: previousMonthDate(day: 12), details: "Fuel", profile: personal)
        addExpense(categoryName: "Shopping", amount: 100_000, date: previousMonthDate(day: 15), details: "Clothing", profile: family)
        addExpense(categoryName: "Utilities", amount: 50_000, date: previousMonthDate(day: 18), details: "Internet", profile: business)
        addExpense(categoryName: "Entertainment", amount: 40_000, date: previousMonthDate(day: 21), details: "Cinema", profile: personal)
        addExpense(categoryName: "Health", amount: 25_000, date: previousMonthDate(day: 24), details: "Checkup", profile: family)
        addExpense(categoryName: "Education", amount: 15_000, date: previousMonthDate(day: 27), details: "Books", profile: business)

        if let freelance = category("Freelance", .income) {
            let freelanceDate = previousMonthDate(day: 20)
            transactions.append(
                Transaction(
                    kind: .income,
                    amount: 1_500_000,
                    date: freelanceDate,
                    title: freelance.name,
                    details: "Design project",
                    categoryID: freelance.id,
                    profileID: business.id,
                    createdAt: freelanceDate
                )
            )
        }

        return AppData(
            profiles: profiles,
            categories: categories,
            transactions: transactions,
            settings: AppSettings(),
            schemaVersion: AppData.currentSchemaVersion
        )
    }
}
