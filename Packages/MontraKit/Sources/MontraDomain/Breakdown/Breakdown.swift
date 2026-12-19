import Foundation

/// Category breakdown for a kind (income or expense) over a date range, with an optional live
/// search applied to the returned row list.
///
/// Search semantics:
/// - `total`, `topRows`, `othersTotal` and `allRows` always describe the full, unfiltered range, so
///   summary totals and the compact "top 3 + Other" card never change while typing a search.
/// - `rows` is the list to display. It equals `allRows` when no search is active, otherwise it only
///   contains rows whose name matches `searchText` (case/diacritic-insensitive). It can be empty.
/// - `filteredBySearch` is true whenever a non-empty `searchText` was applied to `rows`.
public struct Breakdown: Equatable, Sendable {
    /// Unfiltered total for the range (positive magnitude).
    public var total: Decimal
    /// Rows to display: filtered by `searchText` when one is active, otherwise all rows.
    /// Sorted largest first.
    public var rows: [BreakdownRow]
    /// Compact card rows: top 3 rows plus an aggregated `Other` row when there are more than 3
    /// categories in the unfiltered range. Never affected by `searchText`.
    public var topRows: [BreakdownRow]
    /// Sum of amounts aggregated into the `Other` row; zero when there are 3 or fewer categories.
    public var othersTotal: Decimal
    /// Every unfiltered row for the range, sorted largest first.
    public var allRows: [BreakdownRow]
    /// Trimmed search text applied to `rows` (empty when unfiltered).
    public var searchText: String
    /// True when `rows` is filtered by a non-empty search query.
    public var filteredBySearch: Bool

    public init(
        total: Decimal,
        rows: [BreakdownRow],
        topRows: [BreakdownRow],
        othersTotal: Decimal,
        allRows: [BreakdownRow]? = nil,
        searchText: String = "",
        filteredBySearch: Bool = false
    ) {
        self.total = total
        self.rows = rows
        self.topRows = topRows
        self.othersTotal = othersTotal
        self.allRows = allRows ?? rows
        self.searchText = searchText
        self.filteredBySearch = filteredBySearch
    }

    /// Empty breakdown with zero totals.
    public static let empty = Breakdown(total: 0, rows: [], topRows: [], othersTotal: 0)
}
