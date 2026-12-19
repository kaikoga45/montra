import Foundation

/// Overview period selector: Month, Year or All Time (unbounded history).
public enum Period: String, CaseIterable, Codable, Hashable, Sendable {
    case month
    case year
    case allTime

    /// Title shown in the period segmented control.
    public var displayName: String {
        switch self {
        case .month: return "Month"
        case .year: return "Year"
        case .allTime: return "All Time"
        }
    }

    /// Label used in summary copy, e.g. `+Rp2.340.000 this month` / `+Rp10.290.500 since opening`.
    public var scopeLabel: String {
        switch self {
        case .month: return "this month"
        case .year: return "this year"
        case .allTime: return "since opening"
        }
    }
}
