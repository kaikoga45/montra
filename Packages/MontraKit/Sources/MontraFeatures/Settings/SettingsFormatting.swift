import Foundation
import MontraDomain

// MARK: - SettingsFormatting

/// Shared, side-effect-free formatting and filtering helpers for the Settings feature.
enum SettingsFormatting {

    // MARK: - Dates

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()

    /// Date and time for the last-backup row, e.g. `Dec 14, 2026, 9:41 PM`.
    static func backupTimestamp(_ date: Date) -> String {
        "\(dateFormatter.string(from: date)), \(timeFormatter.string(from: date))"
    }

    /// Date-only text for alerts, e.g. `Dec 14, 2026`.
    static func backupDate(_ date: Date) -> String {
        dateFormatter.string(from: date)
    }

    // MARK: - Search

    private static func folded(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            )
    }

    /// Case- and diacritic-insensitive substring match; an empty query matches everything.
    static func matches(query: String, in candidate: String) -> Bool {
        let needle = folded(query)
        guard !needle.isEmpty else { return true }
        return folded(candidate).contains(needle)
    }

    // MARK: - Counts & labels

    /// Number of transactions shown for a profile: transfers count for both involved profiles.
    static func transactionCount(for profileID: UUID, in data: AppData) -> Int {
        data.transactions.reduce(0) { partial, transaction in
            let involvesProfile = transaction.profileID == profileID
                || (transaction.kind == .transfer && transaction.transferToProfileID == profileID)
            return partial + (involvesProfile ? 1 : 0)
        }
    }

    static func transactionsLabel(_ count: Int) -> String {
        "\(count) transaction\(count == 1 ? "" : "s")"
    }

    static func rowsFoundLabel(_ count: Int) -> String {
        "\(count) row\(count == 1 ? "" : "s") found"
    }

    static func categoriesLabel(_ count: Int) -> String {
        "\(count) categor\(count == 1 ? "y" : "ies")"
    }

    /// Value shown on the Currency row in Settings.
    static func currencyRowValue(for currency: Currency) -> String {
        switch currency {
        case .idr:
            return "IDR Rp — Indonesian Rupiah"
        case .usd:
            return "USD $ — US Dollar"
        }
    }

    /// Joins row numbers as plain English: `14`, `14 and 57`, `14, 22 and 57`.
    static func rowList(_ numbers: [Int]) -> String {
        let values = numbers.map(String.init)
        guard let last = values.last else { return "" }
        if values.count == 1 { return last }
        return values.dropLast().joined(separator: ", ") + " and " + last
    }
}
