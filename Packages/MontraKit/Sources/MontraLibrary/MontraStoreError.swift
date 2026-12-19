import Foundation

/// Typed store mutation errors with short, user-facing messages.
public enum MontraStoreError: LocalizedError, Equatable, Sendable {
    case emptyName
    case invalidAmount
    case lastProfile
    case categoryInUse(transactionCount: Int)
    case notFound
    case duplicateNotAllowed

    public var errorDescription: String? {
        switch self {
        case .emptyName:
            return "Name can't be empty."
        case .invalidAmount:
            return "Enter an amount greater than zero."
        case .lastProfile:
            return "You need at least one profile. Add another profile before deleting this one."
        case .categoryInUse(let transactionCount):
            let noun = transactionCount == 1 ? "transaction uses" : "transactions use"
            return "\(transactionCount) \(noun) this category. Reassign them to Uncategorized before deleting this category."
        case .notFound:
            return "This item no longer exists."
        case .duplicateNotAllowed:
            return "That action isn't allowed."
        }
    }
}
