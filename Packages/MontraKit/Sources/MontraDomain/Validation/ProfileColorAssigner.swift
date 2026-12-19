import Foundation

/// Automatic profile colour rule. Colours are never user-picked.
/// Picks the first unused tone in `PaletteTone.allCases` order (blue, orange, purple, green, red,
/// pink) and cycles through the order once every tone is in use.
public enum ProfileColorAssigner {

    /// Next tone for a new profile given the tones already used by existing profiles.
    public static func nextTone(used: [PaletteTone]) -> PaletteTone {
        let all = PaletteTone.allCases
        let usedSet = Set(used)
        if let unused = all.first(where: { !usedSet.contains($0) }) {
            return unused
        }
        guard !all.isEmpty else { return .blue }
        return all[used.count % all.count]
    }

    /// Convenience: next tone for a new profile given the existing profiles.
    public static func nextTone(for profiles: [Profile]) -> PaletteTone {
        nextTone(used: profiles.map(\.colorTone))
    }
}
