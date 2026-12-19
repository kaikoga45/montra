import Foundation

/// Accent tones available to profiles and category visualisations.
/// The declaration order is the profile colour assignment order.
public enum PaletteTone: String, Codable, CaseIterable, Sendable, Hashable {
    case blue
    case orange
    case purple
    case green
    case red
    case pink
}
