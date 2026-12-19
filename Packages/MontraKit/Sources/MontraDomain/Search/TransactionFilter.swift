import Foundation

/// Composable filter for transaction lists. All populated criteria must match.
///
/// - `query`: case/diacritic-insensitive substring match across title, details, category name,
///   profile name (and destination profile name for transfers).
/// - `profileIDs`: when non-nil, keeps transactions whose profile is in the set; transfers match
///   when either the source or destination profile is in the set.
/// - `categoryIDs`: when non-nil, keeps transactions whose category is in the set. Transfers never
///   carry a category, so they are excluded while a category filter is active.
/// - `from` / `to`: calendar-day inclusive bounds. `from` includes everything from the start of
///   its day and `to` includes everything through the end of its day (using `Calendar.current`),
///   so date-picker values behave as whole-day bounds regardless of the time component.
/// - `kind`: when non-nil, keeps only transactions of that kind.
/// - `includeTransfers`: when false, transfers are always excluded.
public struct TransactionFilter: Equatable, Hashable, Sendable {
    public var query: String
    public var profileIDs: Set<UUID>?
    public var categoryIDs: Set<UUID>?
    public var from: Date?
    public var to: Date?
    public var kind: TransactionKind?
    public var includeTransfers: Bool

    public init(
        query: String = "",
        profileIDs: Set<UUID>? = nil,
        categoryIDs: Set<UUID>? = nil,
        from: Date? = nil,
        to: Date? = nil,
        kind: TransactionKind? = nil,
        includeTransfers: Bool = true
    ) {
        self.query = query
        self.profileIDs = profileIDs
        self.categoryIDs = categoryIDs
        self.from = from
        self.to = to
        self.kind = kind
        self.includeTransfers = includeTransfers
    }

    /// True when the transaction satisfies every active criterion.
    public func matches(_ transaction: Transaction, data: AppData) -> Bool {
        if !includeTransfers && transaction.kind == .transfer { return false }

        if let kind, transaction.kind != kind { return false }

        if let profileIDs {
            let sourceMatches = profileIDs.contains(transaction.profileID)
            let destinationMatches = transaction.kind == .transfer
                && (transaction.transferToProfileID.map { profileIDs.contains($0) } ?? false)
            if !sourceMatches && !destinationMatches { return false }
        }

        if let categoryIDs {
            guard let categoryID = transaction.categoryID, categoryIDs.contains(categoryID) else {
                return false
            }
        }

        if let from {
            let lowerBound = Calendar.current.startOfDay(for: from)
            if transaction.date < lowerBound { return false }
        }
        if let to {
            let upperBound = PeriodCalculator.endOfDay(for: to, calendar: Calendar.current)
            if transaction.date > upperBound { return false }
        }

        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedQuery.isEmpty {
            var candidates: [String] = [transaction.title, transaction.details]
            if let categoryID = transaction.categoryID,
               let category = data.categories.first(where: { $0.id == categoryID }) {
                candidates.append(category.name)
            }
            if let profile = data.profiles.first(where: { $0.id == transaction.profileID }) {
                candidates.append(profile.name)
            }
            if let destinationID = transaction.transferToProfileID,
               let destination = data.profiles.first(where: { $0.id == destinationID }) {
                candidates.append(destination.name)
            }
            if !SearchText.matches(query: trimmedQuery, in: candidates) { return false }
        }

        return true
    }

    /// Convenience: returns the transactions that match, preserving input order.
    public func filter(_ transactions: [Transaction], data: AppData) -> [Transaction] {
        transactions.filter { matches($0, data: data) }
    }
}
