import Foundation

/// User-selected appearance. Mapping to a SwiftUI `ColorScheme` lives in the UI layer.
public enum AppearancePreference: String, Codable, CaseIterable, Sendable, Hashable {
    case system
    case light
    case dark

    /// Title shown in the Appearance picker.
    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}
