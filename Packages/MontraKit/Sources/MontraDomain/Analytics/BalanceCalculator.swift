import Foundation

/// Pure derived balances. Balances are never stored: they are always computed from opening
/// balances plus transactions so arithmetic can never drift from the records.
public enum BalanceCalculator {

    /// Current balance of a single profile.
    /// Income adds, expenses subtract, transfers subtract from the source and add to the destination.
    public static func balance(for profileID: UUID, in data: AppData) -> Decimal {
        guard let profile = data.profiles.first(where: { $0.id == profileID }) else { return 0 }
        var total = profile.openingBalance
        for transaction in data.transactions {
            total += effect(of: transaction, on: profileID, exists: { _ in true })
        }
        return total
    }

    /// Current balance for every profile, keyed by profile id.
    public static func balances(in data: AppData) -> [UUID: Decimal] {
        let knownProfiles = Set(data.profiles.map(\.id))
        var result: [UUID: Decimal] = [:]
        for profile in data.profiles {
            result[profile.id] = profile.openingBalance
        }
        for transaction in data.transactions {
            apply(transaction, to: &result, knownProfiles: knownProfiles)
        }
        return result
    }

    /// Sum of all profile balances. Transfers net to zero across profiles.
    public static func consolidatedBalance(in data: AppData) -> Decimal {
        balances(in: data).values.reduce(Decimal(0), +)
    }

    // MARK: - Shared effect helpers

    /// Signed effect of a transaction on one profile's balance.
    /// `exists` lets callers ignore transfers to profiles that no longer exist.
    static func effect(of transaction: Transaction, on profileID: UUID, exists: (UUID) -> Bool) -> Decimal {
        switch transaction.kind {
        case .income:
            return transaction.profileID == profileID ? transaction.amount : 0
        case .expense:
            return transaction.profileID == profileID ? -transaction.amount : 0
        case .transfer:
            var delta: Decimal = 0
            if transaction.profileID == profileID {
                delta -= transaction.amount
            }
            if let destination = transaction.transferToProfileID, destination == profileID, exists(destination) {
                delta += transaction.amount
            }
            return delta
        }
    }

    private static func apply(_ transaction: Transaction, to balances: inout [UUID: Decimal], knownProfiles: Set<UUID>) {
        switch transaction.kind {
        case .income:
            if balances[transaction.profileID] != nil {
                balances[transaction.profileID, default: 0] += transaction.amount
            }
        case .expense:
            if balances[transaction.profileID] != nil {
                balances[transaction.profileID, default: 0] -= transaction.amount
            }
        case .transfer:
            if balances[transaction.profileID] != nil {
                balances[transaction.profileID, default: 0] -= transaction.amount
            }
            if let destination = transaction.transferToProfileID,
               knownProfiles.contains(destination),
               balances[destination] != nil {
                balances[destination, default: 0] += transaction.amount
            }
        }
    }
}
