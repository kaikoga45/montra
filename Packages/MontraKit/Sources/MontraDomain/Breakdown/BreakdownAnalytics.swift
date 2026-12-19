import Foundation

/// Category breakdowns, income breakdowns and expense insights.
public enum BreakdownAnalytics {
    private static let topRowLimit = 3
    private static let otherRowName = "Other"
    private static let uncategorizedName = "Uncategorized"

    /// Breakdown for income or expense transactions in an optional inclusive date range.
    /// Transfers are always excluded. Transactions are grouped by category; categories with
    /// missing/unknown ids fall back to the system Uncategorized category for the kind.
    ///
    /// `searchText` filters only `Breakdown.rows`; `total`, `topRows`, `othersTotal` and `allRows`
    /// keep describing the full unfiltered range.
    public static func breakdown(
        kind: CategoryKind,
        transactions: [Transaction],
        categories: [Category],
        range: DateRange?,
        searchText: String = ""
    ) -> Breakdown {
        let targetKind: TransactionKind = (kind == .income) ? .income : .expense
        let fallbackCategory = uncategorizedCategory(for: kind, in: categories)
        let fallbackTone = CategoryPalette.fallbackTone(forName: uncategorizedName)

        struct Bucket {
            let id: UUID?
            let name: String
            let tone: PaletteTone
            var amount: Decimal
            var count: Int
        }

        var buckets: [UUID?: Bucket] = [:]
        var total: Decimal = 0

        for transaction in transactions where transaction.kind == targetKind {
            if let range, !range.contains(transaction.date) { continue }
            let magnitude = transaction.amount < 0 ? -transaction.amount : transaction.amount
            total += magnitude

            let resolved = transaction.categoryID.flatMap { id in categories.first(where: { $0.id == id }) }
            let key: UUID?
            let name: String
            let tone: PaletteTone

            if let resolved {
                key = resolved.id
                name = resolved.name
                tone = CategoryPalette.tone(for: resolved, in: categories)
            } else if let fallbackCategory {
                key = fallbackCategory.id
                name = fallbackCategory.name
                tone = CategoryPalette.tone(for: fallbackCategory, in: categories)
            } else {
                key = nil
                name = uncategorizedName
                tone = fallbackTone
            }

            if var bucket = buckets[key] {
                bucket.amount += magnitude
                bucket.count += 1
                buckets[key] = bucket
            } else {
                buckets[key] = Bucket(id: key, name: name, tone: tone, amount: magnitude, count: 1)
            }
        }

        let totalDouble = NSDecimalNumber(decimal: total).doubleValue
        let sortedBuckets = buckets.values.sorted { lhs, rhs in
            if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
            let ordered = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if ordered != .orderedSame { return ordered == .orderedAscending }
            return (lhs.id?.uuidString ?? "") < (rhs.id?.uuidString ?? "")
        }

        let allRows: [BreakdownRow] = sortedBuckets.map { bucket in
            let share: Double = totalDouble > 0
                ? NSDecimalNumber(decimal: bucket.amount).doubleValue / totalDouble
                : 0
            return BreakdownRow(
                id: bucket.id,
                name: bucket.name,
                amount: bucket.amount,
                share: clampShare(share),
                tone: bucket.tone,
                transactionCount: bucket.count
            )
        }

        let topRows: [BreakdownRow]
        let othersTotal: Decimal
        if allRows.count > topRowLimit {
            let top = Array(allRows.prefix(topRowLimit))
            let remainder = allRows.dropFirst(topRowLimit)
            let remainderAmount = remainder.reduce(Decimal(0)) { $0 + $1.amount }
            let remainderCount = remainder.reduce(0) { $0 + $1.transactionCount }
            let remainderShare: Double = totalDouble > 0
                ? NSDecimalNumber(decimal: remainderAmount).doubleValue / totalDouble
                : 0
            let otherRow = BreakdownRow(
                id: nil,
                name: otherRowName,
                amount: remainderAmount,
                share: clampShare(remainderShare),
                tone: .purple,
                transactionCount: remainderCount
            )
            topRows = top + [otherRow]
            othersTotal = remainderAmount
        } else {
            topRows = allRows
            othersTotal = 0
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filteredBySearch = !query.isEmpty
        let rows: [BreakdownRow]
        if filteredBySearch {
            rows = allRows.filter { SearchText.matches(query: query, in: $0.name) }
        } else {
            rows = allRows
        }

        return Breakdown(
            total: total,
            rows: rows,
            topRows: topRows,
            othersTotal: othersTotal,
            allRows: allRows,
            searchText: query,
            filteredBySearch: filteredBySearch
        )
    }

    /// Expense insights for `range` compared against the previous calendar month.
    /// `averagePerDay` is the current total divided by the number of calendar days in `range`;
    /// `topCategory` comes from the unfiltered current breakdown; `deltaFromPreviousMonth` is
    /// `currentTotal - previousMonthTotal` (negative = spent less).
    public static func expenseInsights(
        transactions: [Transaction],
        categories: [Category],
        range: DateRange,
        data: AppData,
        calendar: Calendar
    ) -> ExpenseInsights {
        let current = breakdown(kind: .expense, transactions: transactions, categories: categories, range: range)
        let days = max(1, range.dayCount(calendar: calendar))
        let averagePerDay = current.total / Decimal(days)

        let previousRange = PeriodCalculator.previousMonthRange(containing: range.start, calendar: calendar)
        let previous = breakdown(kind: .expense, transactions: transactions, categories: categories, range: previousRange)

        return ExpenseInsights(
            averagePerDay: averagePerDay,
            topCategory: current.allRows.first,
            previousMonthTotal: previous.total,
            deltaFromPreviousMonth: current.total - previous.total
        )
    }

    /// Convenience wrapper for income breakdowns over an optional range.
    public static func incomeBreakdown(
        transactions: [Transaction],
        categories: [Category],
        range: DateRange?
    ) -> Breakdown {
        breakdown(kind: .income, transactions: transactions, categories: categories, range: range)
    }

    // MARK: - Private

    private static func uncategorizedCategory(for kind: CategoryKind, in categories: [Category]) -> Category? {
        if let systemNamed = categories.first(where: {
            $0.kind == kind && $0.isSystem && SearchText.equals($0.name, uncategorizedName)
        }) {
            return systemNamed
        }
        if let named = categories.first(where: {
            $0.kind == kind && SearchText.equals($0.name, uncategorizedName)
        }) {
            return named
        }
        return categories.first(where: { $0.kind == kind && $0.isSystem })
    }

    private static func clampShare(_ share: Double) -> Double {
        guard share.isFinite else { return 0 }
        return min(max(share, 0), 1)
    }
}
