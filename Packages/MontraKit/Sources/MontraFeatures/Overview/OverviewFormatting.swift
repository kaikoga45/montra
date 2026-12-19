import Foundation

// MARK: - OverviewFormatting

/// Shared date formatting and search matching helpers for the Overview feature.
enum OverviewFormatting {

    private static let tooltipDateFormatter = makeFormatter("EEE, MMM d")
    private static let monthFormatter = makeFormatter("MMM")
    private static let monthDayFormatter = makeFormatter("MMM d")
    private static let yearFormatter = makeFormatter("yyyy")

    /// Tooltip date such as `Mon, Dec 14`.
    static func tooltipDate(_ date: Date) -> String {
        tooltipDateFormatter.string(from: date)
    }

    /// Short month abbreviation such as `Dec`.
    static func month(_ date: Date) -> String {
        monthFormatter.string(from: date)
    }

    /// Month and day such as `Dec 1`, used for Month period axis ticks.
    static func monthDay(_ date: Date) -> String {
        monthDayFormatter.string(from: date)
    }

    /// Four-digit year such as `2026`, used for All Time axis ticks and tooltip titles.
    static func year(_ date: Date) -> String {
        yearFormatter.string(from: date)
    }

    /// Case-, diacritic- and width-insensitive substring match with a trimmed query.
    static func matches(query: String, candidate: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        return candidate.range(
            of: needle,
            options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        ) != nil
    }

    private static func makeFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }
}
