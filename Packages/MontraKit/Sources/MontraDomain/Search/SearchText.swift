import Foundation

/// Case- and diacritic-insensitive text matching shared by search filters and breakdown rows.
enum SearchText {
    static func fold(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            )
    }

    /// True when `candidate` contains `query`, ignoring case and diacritics. Empty queries match.
    static func matches(query: String, in candidate: String) -> Bool {
        let needle = fold(query)
        if needle.isEmpty { return true }
        return fold(candidate).contains(needle)
    }

    /// True when any candidate contains `query`, ignoring case and diacritics. Empty queries match.
    static func matches(query: String, in candidates: [String]) -> Bool {
        let needle = fold(query)
        if needle.isEmpty { return true }
        return candidates.contains { fold($0).contains(needle) }
    }

    /// Exact folded equality, useful for name lookups that ignore case and diacritics.
    static func equals(_ lhs: String, _ rhs: String) -> Bool {
        fold(lhs) == fold(rhs)
    }
}
