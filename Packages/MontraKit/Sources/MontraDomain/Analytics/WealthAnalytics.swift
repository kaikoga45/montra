import Foundation

/// Overview wealth summary and time series.
public enum WealthAnalytics {

    /// Summary for `period`, optionally scoped to one profile.
    ///
    /// - `.month` / `.year`: totals are restricted to the current calendar month / year.
    /// - `.allTime`: full history. `periodChange` is `totalWealth - sum of opening balances`
    ///   (equal to all-time income minus expenses for all profiles; for a single profile it also
    ///   includes transfers in/out). `periodLabel` is `"since opening"`.
    ///
    /// `periodChange` always nets income, expenses and (for a single profile) transfers; for all
    /// profiles transfers cancel out.
    public static func summary(
        period: Period,
        profileID: UUID?,
        data: AppData,
        now: Date,
        calendar: Calendar
    ) -> ScopeSummary {
        let totalWealth: Decimal
        let openingTotal: Decimal
        if let profileID {
            totalWealth = BalanceCalculator.balance(for: profileID, in: data)
            openingTotal = data.profiles.first(where: { $0.id == profileID })?.openingBalance ?? 0
        } else {
            totalWealth = BalanceCalculator.consolidatedBalance(in: data)
            openingTotal = data.profiles.reduce(Decimal(0)) { $0 + $1.openingBalance }
        }

        // nil for .allTime (unbounded history).
        let range = PeriodCalculator.range(for: period, containing: now, calendar: calendar)

        var income: Decimal = 0
        var expenses: Decimal = 0
        var change: Decimal = 0

        for transaction in data.transactions {
            if let range, !range.contains(transaction.date) { continue }
            let amount = transaction.amount < 0 ? -transaction.amount : transaction.amount
            switch transaction.kind {
            case .income:
                if profileID == nil || transaction.profileID == profileID {
                    income += amount
                    change += amount
                }
            case .expense:
                if profileID == nil || transaction.profileID == profileID {
                    expenses += amount
                    change -= amount
                }
            case .transfer:
                guard let profileID else { break }
                if transaction.profileID == profileID { change -= amount }
                if transaction.transferToProfileID == profileID { change += amount }
            }
        }

        let periodChange: Decimal
        if range == nil {
            // All Time: net change since opening.
            periodChange = totalWealth - openingTotal
        } else {
            periodChange = change
        }

        return ScopeSummary(
            totalWealth: totalWealth,
            periodChange: periodChange,
            income: income,
            expenses: expenses,
            periodLabel: period.scopeLabel
        )
    }

    /// Daily closing balances for the selected period, optionally scoped to one profile.
    ///
    /// - `.month` / `.year`: every calendar day of the current month / year containing `now`.
    /// - `.allTime`: every day from the earliest activity day (earliest in-scope profile
    ///   `createdAt` or earliest in-scope transaction day) through today (`startOfDay(for: now)`),
    ///   ascending. With no activity at all it returns a single point at today with the opening
    ///   balance (0 for empty data).
    ///
    /// Each point is derived from opening balances plus all transactions dated on or before that
    /// day (transfers subtract from the source and add to the destination for single-profile scope
    /// and cancel out for the consolidated scope).
    public static func series(
        period: Period,
        profileID: UUID?,
        data: AppData,
        now: Date,
        calendar: Calendar
    ) -> [DailyPoint] {
        let opening: Decimal
        let scopedProfiles: [Profile]
        if let profileID {
            if let profile = data.profiles.first(where: { $0.id == profileID }) {
                opening = profile.openingBalance
                scopedProfiles = [profile]
            } else {
                opening = 0
                scopedProfiles = []
            }
        } else {
            opening = data.profiles.reduce(Decimal(0)) { $0 + $1.openingBalance }
            scopedProfiles = data.profiles
        }

        struct Effect {
            let date: Date
            let amount: Decimal
        }

        let today = calendar.startOfDay(for: now)
        var effects: [Effect] = []
        effects.reserveCapacity(data.transactions.count)
        var earliestActivity: Date?

        func noteActivity(_ date: Date) {
            guard period == .allTime else { return }
            if let current = earliestActivity {
                earliestActivity = min(current, date)
            } else {
                earliestActivity = date
            }
        }

        if period == .allTime {
            for profile in scopedProfiles {
                noteActivity(profile.createdAt)
            }
        }

        for transaction in data.transactions {
            let amount = transaction.amount < 0 ? -transaction.amount : transaction.amount
            if let profileID {
                switch transaction.kind {
                case .income:
                    if transaction.profileID == profileID {
                        effects.append(Effect(date: transaction.date, amount: amount))
                        noteActivity(transaction.date)
                    }
                case .expense:
                    if transaction.profileID == profileID {
                        effects.append(Effect(date: transaction.date, amount: -amount))
                        noteActivity(transaction.date)
                    }
                case .transfer:
                    let isSource = transaction.profileID == profileID
                    let isDestination = transaction.transferToProfileID == profileID
                    if isSource {
                        effects.append(Effect(date: transaction.date, amount: -amount))
                    }
                    if isDestination {
                        effects.append(Effect(date: transaction.date, amount: amount))
                    }
                    if isSource || isDestination {
                        noteActivity(transaction.date)
                    }
                }
            } else {
                switch transaction.kind {
                case .income:
                    effects.append(Effect(date: transaction.date, amount: amount))
                    noteActivity(transaction.date)
                case .expense:
                    effects.append(Effect(date: transaction.date, amount: -amount))
                    noteActivity(transaction.date)
                case .transfer:
                    // Transfers are internal movements and net to zero across all profiles, but
                    // they still count as activity for the All Time start day.
                    noteActivity(transaction.date)
                }
            }
        }
        effects.sort { $0.date < $1.date }

        let bounds: (start: Date, end: Date)
        switch period {
        case .month, .year:
            if let range = PeriodCalculator.range(for: period, containing: now, calendar: calendar) {
                bounds = (calendar.startOfDay(for: range.start), calendar.startOfDay(for: range.end))
            } else {
                bounds = (today, today)
            }
        case .allTime:
            let start = earliestActivity.map { min(calendar.startOfDay(for: $0), today) } ?? today
            bounds = (start, today)
        }

        var points: [DailyPoint] = []
        var running = opening
        var effectIndex = 0
        var day = bounds.start

        while day <= bounds.end {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day), nextDay > day else {
                while effectIndex < effects.count {
                    running += effects[effectIndex].amount
                    effectIndex += 1
                }
                points.append(DailyPoint(date: day, balance: running))
                break
            }
            while effectIndex < effects.count && effects[effectIndex].date < nextDay {
                running += effects[effectIndex].amount
                effectIndex += 1
            }
            points.append(DailyPoint(date: day, balance: running))
            day = nextDay
        }

        return points
    }
}
