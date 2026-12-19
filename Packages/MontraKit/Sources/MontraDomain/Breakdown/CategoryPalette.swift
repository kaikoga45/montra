import Foundation

/// Deterministic category colour assignment used by breakdowns and category avatars.
///
/// Well-known category names map to fixed tones (Food orange, Housing red, Transport blue,
/// Shopping pink, Utilities purple, Entertainment purple, Health green, Education orange,
/// Salary green, Freelance blue). Any other category falls back to its position in the supplied
/// category list, then to a stable hash of its name/id, so colours never change between launches.
public enum CategoryPalette {

    /// Tone for a category, using its name first and its position in `categories` as fallback.
    public static func tone(for category: Category, in categories: [Category] = []) -> PaletteTone {
        if let named = namedTone(for: category.name) { return named }
        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            let all = PaletteTone.allCases
            return all[index % all.count]
        }
        return fallbackTone(forName: category.name)
    }

    /// Fixed tone for well-known category names (case/diacritic-insensitive), or nil when unknown.
    public static func namedTone(for name: String) -> PaletteTone? {
        switch SearchText.fold(name) {
        case "food", "groceries", "dining": return .orange
        case "housing", "rent": return .red
        case "transport", "transportation": return .blue
        case "shopping": return .pink
        case "utilities": return .purple
        case "entertainment": return .purple
        case "health": return .green
        case "education": return .orange
        case "salary": return .green
        case "freelance": return .blue
        default: return nil
        }
    }

    /// Stable fallback tone for any display name.
    public static func fallbackTone(forName name: String) -> PaletteTone {
        let all = PaletteTone.allCases
        let folded = SearchText.fold(name)
        var hash: UInt64 = 5381
        for scalar in folded.unicodeScalars {
            hash = (hash &* 33) &+ UInt64(scalar.value)
        }
        return all[Int(hash % UInt64(all.count))]
    }
}
