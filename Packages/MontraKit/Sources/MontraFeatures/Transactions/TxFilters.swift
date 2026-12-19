import Foundation
import MontraDomain

// MARK: - TxFilters

/// Filter state shared by the Transactions screen, its filter sheet and its pickers.
/// An empty profile or category set means "all"; `dateFilter` defaults to the current month,
/// which scopes the list and cards without counting as an active filter.
struct TxFilters: Equatable {
    var profileIDs: Set<UUID> = []
    var categoryIDs: Set<UUID> = []
    var dateFilter: TransactionDateFilter = .month
    var mode: TxListMode = .all

    // MARK: - Date range

    /// Resolved inclusive range for the active date filter; `nil` means All Time (unbounded).
    func dateRange(now: Date = Date(), calendar: Calendar = .current) -> DateRange? {
        dateFilter.range(containing: now, calendar: calendar)
    }

    /// Derived lower bound passed to `TransactionFilter`; `nil` when unbounded.
    func fromDate(now: Date = Date(), calendar: Calendar = .current) -> Date? {
        dateRange(now: now, calendar: calendar)?.start
    }

    /// Derived upper bound passed to `TransactionFilter`; `nil` when unbounded.
    func toDate(now: Date = Date(), calendar: Calendar = .current) -> Date? {
        dateRange(now: now, calendar: calendar)?.end
    }

    // MARK: - Activation

    var hasProfileFilter: Bool { !profileIDs.isEmpty }
    var hasCategoryFilter: Bool { !categoryIDs.isEmpty }

    /// Month is the default period and is not an active filter; Year, All Time and custom
    /// ranges (including quick ranges) are active.
    var hasDateFilter: Bool { !dateFilter.isDefault }

    var hasChipFilters: Bool { hasProfileFilter || hasCategoryFilter || hasDateFilter }

    /// Number of active filter criteria, including a non-All type selection.
    var activeFilterCount: Int {
        var count = 0
        if hasProfileFilter { count += 1 }
        if hasCategoryFilter { count += 1 }
        if hasDateFilter { count += 1 }
        if mode != .all { count += 1 }
        return count
    }

    /// Clears the visible chip filters (profile, category and date) back to their defaults;
    /// the type mode stays as chosen. "Clear All Filters" resets the whole struct instead.
    mutating func clearChipFilters() {
        profileIDs = []
        categoryIDs = []
        dateFilter = .month
    }

    // MARK: - Effective domain filter

    /// Domain filter for the current criteria and live search query.
    func transactionFilter(
        query: String,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> TransactionFilter {
        let range = dateRange(now: now, calendar: calendar)
        return TransactionFilter(
            query: query,
            profileIDs: profileIDs.isEmpty ? nil : profileIDs,
            categoryIDs: categoryIDs.isEmpty ? nil : categoryIDs,
            from: range?.start,
            to: range?.end,
            kind: mode.transactionKind,
            includeTransfers: true
        )
    }

    // MARK: - Summaries

    func profileSummary(profiles: [Profile]) -> String {
        let selected = profiles.filter { profileIDs.contains($0.id) }
        guard let first = selected.first else { return "All Profiles" }
        return selected.count == 1 ? first.name : "\(first.name) + \(selected.count - 1) more"
    }

    func categorySummary(categories: [MontraDomain.Category]) -> String {
        let selected = categories.filter { categoryIDs.contains($0.id) }
        guard let first = selected.first else { return "All Categories" }
        return selected.count == 1 ? first.name : "\(first.name) + \(selected.count - 1) more"
    }

    /// Chip text for a non-default date filter; `nil` for the default Month period.
    func dateSummary(now: Date = Date(), calendar: Calendar = .current) -> String? {
        guard hasDateFilter else { return nil }
        switch dateFilter {
        case .month, .year:
            guard let range = dateFilter.range(containing: now, calendar: calendar) else { return nil }
            return TxFormat.dateRangePill(range, calendar: calendar)
        case .allTime:
            return "All Time"
        case .custom(let range):
            return TxFormat.dateRangePill(range, calendar: calendar)
        }
    }

    /// One-line description of the profile, category and date filters (not the type mode).
    func chipSummary(
        profiles: [Profile],
        categories: [MontraDomain.Category],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        var parts: [String] = []
        if hasProfileFilter { parts.append(profileSummary(profiles: profiles)) }
        if hasCategoryFilter { parts.append(categorySummary(categories: categories)) }
        if let dateSummary = dateSummary(now: now, calendar: calendar) {
            parts.append(dateSummary)
        }
        return parts.joined(separator: " · ")
    }
}
