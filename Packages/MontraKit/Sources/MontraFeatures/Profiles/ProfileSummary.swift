import Foundation
import MontraDomain

// MARK: - ProfileSummary

/// Derived per-profile values displayed on a profile card: the stored profile, its current
/// balance, and how many transactions involve it (including transfers on either side).
struct ProfileSummary: Identifiable {
    let profile: Profile
    let balance: Decimal
    let transactionCount: Int

    var id: UUID { profile.id }
}

// MARK: - ProfileSummaryBuilder

/// Pure builder and search filter for the Profiles list. Derived values are computed once per
/// screen render rather than per row.
enum ProfileSummaryBuilder {

    /// True when the transaction belongs to the profile: as its owner, or as either side of a transfer.
    static func involves(_ transaction: Transaction, profileID: UUID) -> Bool {
        if transaction.profileID == profileID { return true }
        return transaction.kind == .transfer && transaction.transferToProfileID == profileID
    }

    /// Builds summaries in the store's profile order using a single pass over transactions.
    static func summaries(from data: AppData) -> [ProfileSummary] {
        let balances = BalanceCalculator.balances(in: data)

        var counts: [UUID: Int] = [:]
        for transaction in data.transactions {
            counts[transaction.profileID, default: 0] += 1
            if transaction.kind == .transfer,
               let destination = transaction.transferToProfileID,
               destination != transaction.profileID {
                counts[destination, default: 0] += 1
            }
        }

        return data.profiles.map { profile in
            ProfileSummary(
                profile: profile,
                balance: balances[profile.id] ?? profile.openingBalance,
                transactionCount: counts[profile.id] ?? 0
            )
        }
    }

    /// Filters summaries by profile name, case- and diacritic-insensitively. An empty query
    /// returns every summary.
    static func filter(_ summaries: [ProfileSummary], query: String) -> [ProfileSummary] {
        let needle = folded(query)
        guard !needle.isEmpty else { return summaries }
        return summaries.filter { folded($0.profile.name).contains(needle) }
    }

    /// Case-, diacritic- and width-insensitive folding used for live profile search.
    static func folded(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            )
    }
}
