import Foundation

/// Groups transactions into day sections for the Transactions list.
public enum TransactionGrouping {

    /// Groups by calendar day. Days are ordered newest first; within each day transactions are
    /// ordered newest first by `date`, then `createdAt`, then id for deterministic ties.
    public static func groupedByDay(
        _ transactions: [Transaction],
        calendar: Calendar
    ) -> [(day: Date, transactions: [Transaction])] {
        let grouped = Dictionary(grouping: transactions) { calendar.startOfDay(for: $0.date) }
        let sections: [(day: Date, transactions: [Transaction])] = grouped
            .map { (day: $0.key, transactions: sortedNewestFirst($0.value)) }
            .sorted { $0.day > $1.day }
        return sections
    }

    /// Newest-first ordering used inside each day section.
    public static func sortedNewestFirst(_ transactions: [Transaction]) -> [Transaction] {
        transactions.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString > rhs.id.uuidString
        }
    }
}
