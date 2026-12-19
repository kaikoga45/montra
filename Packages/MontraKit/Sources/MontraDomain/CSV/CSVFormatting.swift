import Foundation

/// Internal CSV helpers: column names, date/amount formatting, RFC 4180 quoting and the shared
/// "description" representation of a transaction.
enum CSVFormatting {
    static let columns = ["date", "description", "category", "profile", "type", "amount"]
    static let transferTitle = "Transfer"
    static let uncategorizedName = "Uncategorized"

    // MARK: - Calendar & dates

    /// Gregorian calendar in the device's current time zone, used for `yyyy-MM-dd` dates.
    static var dayCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static func dateFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = dayCalendar
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter
    }

    static func dateString(from date: Date, formatter: DateFormatter) -> String {
        formatter.string(from: date)
    }

    /// Strictly parses `yyyy-MM-dd`. Rejects rolled-over dates and non-padded input.
    /// Returns the start of that calendar day in the current time zone.
    static func date(from string: String, formatter: DateFormatter) -> Date? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 10 else { return nil }
        guard let parsed = formatter.date(from: trimmed) else { return nil }
        guard formatter.string(from: parsed) == trimmed else { return nil }
        return dayCalendar.startOfDay(for: parsed)
    }

    // MARK: - Amounts

    /// Plain decimal amount string without grouping or currency symbols. Negative values keep
    /// a leading minus; positive values have no sign.
    static func plainAmountString(_ amount: Decimal) -> String {
        let magnitude = amount < 0 ? -amount : amount
        let digits = NSDecimalNumber(decimal: magnitude).stringValue
        if amount < 0 && magnitude != 0 { return "-" + digits }
        return digits
    }

    /// Parses a plain decimal amount (optional leading `+`/`-`, digits, at most one `.`).
    /// Rejects grouping separators, currency symbols and empty strings.
    static func parseAmount(_ text: String) -> Decimal? {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return nil }
        let pattern = #"^[+-]?(\d+(\.\d+)?|\.\d+)$"#
        guard body.range(of: pattern, options: .regularExpression) != nil else { return nil }
        if body.hasPrefix("+") {
            body.removeFirst()
        }
        guard let value = Decimal(string: body, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        return value
    }

    // MARK: - Descriptions

    /// The single description column representation of a transaction: `details` when non-empty,
    /// otherwise `title`. Imported rows store the column in `details` and derive `title` from the
    /// category (or `Transfer`), so this representation round-trips.
    static func exportDescription(for transaction: Transaction) -> String {
        let details = transaction.details.trimmingCharacters(in: .whitespacesAndNewlines)
        if !details.isEmpty { return transaction.details }
        return transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func normalizedDescription(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - RFC 4180

    /// Quotes a field when it contains a comma, quote, CR or LF. Embedded quotes are doubled.
    static func escape(_ field: String) -> String {
        let needsQuoting = field.contains(",")
            || field.contains("\"")
            || field.contains("\n")
            || field.contains("\r")
        guard needsQuoting else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func slug(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        var result = ""
        var lastWasDash = false
        for scalar in folded.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                result.unicodeScalars.append(scalar)
                lastWasDash = false
            } else if !lastWasDash && !result.isEmpty {
                result.append("-")
                lastWasDash = true
            }
        }
        while result.hasSuffix("-") { result.removeLast() }
        return result
    }
}
