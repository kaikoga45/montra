import Foundation

/// Categories are grouped as income or expense categories.
public enum CategoryKind: String, Codable, CaseIterable, Sendable, Hashable {
    case income
    case expense

    /// Title used in segmented controls and section headers.
    public var displayName: String {
        switch self {
        case .income: return "Income"
        case .expense: return "Expense"
        }
    }
}
