import Foundation

/// The single app-wide currency. Amounts are never converted between currencies.
public enum Currency: String, Codable, CaseIterable, Sendable, Hashable {
    case idr = "IDR"
    case usd = "USD"

    /// Human readable currency name used in pickers and summaries.
    public var displayName: String {
        switch self {
        case .idr: return "Indonesian Rupiah"
        case .usd: return "US Dollar"
        }
    }

    /// Currency symbol as shown in compact labels.
    public var symbol: String {
        switch self {
        case .idr: return "Rp"
        case .usd: return "$"
        }
    }
}
