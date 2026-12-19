import Foundation

// MARK: - TxSearch

/// Case- and diacritic-insensitive text matching shared by feature pickers and filters.
enum TxSearch {
    private static let locale = Locale(identifier: "en_US_POSIX")
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]

    static func folded(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: options, locale: locale)
    }

    static func matches(query: String, in candidates: [String]) -> Bool {
        let needle = folded(query)
        if needle.isEmpty { return true }
        return candidates.contains { folded($0).contains(needle) }
    }

    static func matches(query: String, in candidate: String) -> Bool {
        matches(query: query, in: [candidate])
    }
}
