import Foundation

/// The three transaction types supported by Montra.
public enum TransactionKind: String, Codable, CaseIterable, Sendable, Hashable {
    case income
    case expense
    case transfer

    /// Title used in pickers, segmented controls and CSV export.
    public var displayName: String {
        switch self {
        case .income: return "Income"
        case .expense: return "Expense"
        case .transfer: return "Transfer"
        }
    }
}
