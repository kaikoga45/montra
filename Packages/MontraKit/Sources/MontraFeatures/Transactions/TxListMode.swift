import Foundation
import MontraDomain

// MARK: - TxListMode

/// The three ways the Transactions screen can scope its list: everything, income only or expenses only.
enum TxListMode: String, CaseIterable, Hashable, Identifiable {
    case all
    case income
    case expense

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .income: return "Income"
        case .expense: return "Expense"
        }
    }

    /// Category kind used for the breakdown card and income-only / expense-only list scope.
    var categoryKind: CategoryKind? {
        switch self {
        case .all: return nil
        case .income: return .income
        case .expense: return .expense
        }
    }

    /// Transaction kind restriction passed to `TransactionFilter`.
    var transactionKind: TransactionKind? {
        switch self {
        case .all: return nil
        case .income: return .income
        case .expense: return .expense
        }
    }
}
