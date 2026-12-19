import Foundation

/// Real-time formatting helpers for editable currency amount text fields.
///
/// The live value is kept in a canonical "raw" form (optional leading minus + plain digits, plus
/// an optional decimal point for USD) while the visible text is grouped for readability. Callers
/// can bind a text field to `liveFormat` / `liveWithSymbol` while typing, parse with
/// `decimal(from:currency:)`, and show `formatted(_:currency:)` once editing ends. No currency
/// symbol is included unless requested.
///
/// Negative input is preserved when the minus is in a sign position: at the start of the text
/// (optionally after whitespace or a leading currency symbol/code such as `Rp`, `$`, `IDR`,
/// `USD`, `US$`) and before any digits. Unicode minus (`−`) and dashes (`–`, `—`) in that
/// position are normalized to ASCII `-`. Minus characters embedded between digits or trailing
/// the value are treated as stray and stripped.
public enum CurrencyInputFormatter {

    // MARK: - Raw canonical input

    /// Canonical raw input derived from arbitrary text field content.
    /// - Sign: a leading minus is preserved as ASCII `"-"`; unicode minus/dashes in a leading sign
    ///   position are normalized; stray/embedded minus characters are stripped. A sign-only input
    ///   (lone `"-"`, `"−"`, `"-Rp"`, `"-$"`) canonicalizes to `"-"` so the field can keep showing
    ///   the sign while typing (and `decimal`/`formatted` still return `nil` with no digits).
    /// - IDR: digits only; separators, letters and symbols are stripped; leading zeros are removed
    ///   (empty stays empty, all zeros collapse to `"0"`, `"-000"` -> `"-0"`).
    /// - USD: digits with an optional single `"."` decimal point; commas, spaces, letters and
    ///   symbols are stripped; at most 2 fractional digits are kept; leading zeros are normalized
    ///   (`"05"` -> `"5"`, `"0.5"` -> `"0.5"`, `"00.5"` -> `"0.5"`). A trailing decimal point is
    ///   preserved (`"5000."`, `"-5000."`) so the caret can continue typing decimals.
    public static func raw(_ text: String, currency: Currency) -> String {
        let negative = isInNegativePosition(text, currency: currency)
        let body: String
        switch currency {
        case .idr:
            body = normalizeIntegerDigits(asciiDigits(in: text))
        case .usd:
            body = normalizeUSD(text)
        }
        return negative ? "-" + body : body
    }

    // MARK: - Live grouped display

    /// Grouped editable display without a currency symbol.
    /// - IDR: dot thousands groups (`"5.000"`, `"5.000.000"`, `"-5.000"`).
    /// - USD: comma groups on the whole part with the typed fractional part preserved exactly
    ///   (`"5,000"`, `"5,000.5"`, `"5,000.50"`, `"5,000."`, `"-5,000.50"`); no forced `.00` while
    ///   typing.
    /// - A leading minus stays in front of the grouped digits (`"-5.000"`, `"-5,000.50"`). Sign-only
    ///   input produces `"-"`. Empty input produces `""`.
    public static func liveText(forRaw raw: String, currency: Currency) -> String {
        let canonical = self.raw(raw, currency: currency)
        guard !canonical.isEmpty else { return "" }

        var negative = false
        var body = canonical
        if body.hasPrefix("-") {
            negative = true
            body.removeFirst()
        }
        // Sign-only input: show just the minus while the user is still typing/pasting.
        guard !body.isEmpty else { return "-" }

        let grouped: String
        switch currency {
        case .idr:
            grouped = group(body, separator: ".")
        case .usd:
            if let dotIndex = body.firstIndex(of: ".") {
                let whole = String(body[..<dotIndex])
                let fraction = String(body[body.index(after: dotIndex)...])
                grouped = group(whole.isEmpty ? "0" : whole, separator: ",") + "." + fraction
            } else {
                grouped = group(body, separator: ",")
            }
        }
        return negative ? "-" + grouped : grouped
    }

    /// Convenience: sanitize arbitrary text and return its live grouped display.
    public static func liveFormat(_ text: String, currency: Currency) -> String {
        liveText(forRaw: raw(text, currency: currency), currency: currency)
    }

    /// Live grouped display with the currency prefix, for fields without a separate symbol label:
    /// IDR `"Rp5.000"`, USD `"$5,000.50"`. Negative values place the minus before the symbol
    /// (`"-Rp5.000"`, `"-$5,000"`), matching `CurrencyFormatter.format`. Returns `""` when the
    /// text contains neither digits nor a minus sign.
    public static func liveWithSymbol(_ text: String, currency: Currency) -> String {
        let canonical = raw(text, currency: currency)
        guard !canonical.isEmpty else { return "" }

        let symbol = currency.symbol
        if canonical.hasPrefix("-") {
            let body = String(canonical.dropFirst())
            return "-" + symbol + (body.isEmpty ? "" : liveText(forRaw: body, currency: currency))
        }
        return symbol + liveText(forRaw: canonical, currency: currency)
    }

    // MARK: - Parsing and final formatting

    /// Parses a decimal from live, raw or `CurrencyFormatter` text, accepting already-present
    /// currency symbols and grouping separators. Returns `nil` for empty or non-numeric text.
    /// - USD: comma is grouping, `"."` is the decimal separator, so `"5,000.50"` -> `5000.5` and
    ///   `"-$5,000.50"` -> `-5000.5`.
    /// - IDR: dots/commas are grouping separators, so `"Rp5.000"` -> `5000` and `"-Rp5.000"` ->
    ///   `-5000`.
    /// - Negative text (`"-500"`, `"-5.000"`, `"-Rp500"`, `"Rp-500"`, `"-$500.00"`, `"−500"`)
    ///   returns a negative decimal. Lone minus / symbol-only text (`"-"`, `"-Rp"`, `"-$"`)
    ///   returns `nil`; negative zero parses as `0`.
    public static func decimal(from text: String, currency: Currency) -> Decimal? {
        // Require at least one digit in the original text (rejects "", "Rp", "$", "-", "-Rp", ".", "abc").
        guard text.contains(where: { $0.isASCII && $0.isNumber }) else { return nil }

        let canonical = raw(text, currency: currency)
        guard !canonical.isEmpty else { return nil }

        let negative = canonical.hasPrefix("-")
        var magnitude = negative ? String(canonical.dropFirst()) : canonical
        if magnitude.hasSuffix(".") {
            magnitude.removeLast()
        }
        guard !magnitude.isEmpty else { return nil }
        guard let value = Decimal(string: magnitude, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        if negative && value != 0 {
            return -value
        }
        return value
    }

    /// Final display formatted through `CurrencyFormatter` (`"Rp5.000"`, `"$5,000.50"`,
    /// `"-Rp500"`, `"-$500.00"`) when the text represents a value, or `nil` when it is
    /// empty/non-numeric so callers keep placeholders. Negative zero formats without a sign.
    public static func formatted(_ text: String, currency: Currency) -> String? {
        guard let value = decimal(from: text, currency: currency) else { return nil }
        return CurrencyFormatter.format(value, currency: currency)
    }

    // MARK: - Sign detection

    /// Characters treated as a minus sign in a sign position.
    private static let minusCharacters: Set<Character> = [
        "-",        // ASCII hyphen-minus
        "\u{2212}", // minus sign
        "\u{2013}", // en dash
        "\u{2014}", // em dash
        "\u{2012}", // figure dash
        "\u{2010}", // hyphen
        "\u{2011}", // non-breaking hyphen
        "\u{FF0D}", // fullwidth hyphen-minus
    ]

    /// Lowercased currency prefix tokens accepted before a minus sign (e.g. `"-Rp500"`,
    /// `"Rp-500"`, `"-$5"`, `"$-5"`, `"USD -5"`).
    private static func currencyPrefixTokens(for currency: Currency) -> [String] {
        switch currency {
        case .idr:
            return ["rp", "idr"]
        case .usd:
            return ["us$", "usd", "$"]
        }
    }

    /// True when the first meaningful character is a minus sign, skipping leading whitespace and
    /// an optional leading currency symbol/code.
    private static func isInNegativePosition(_ text: String, currency: Currency) -> Bool {
        var remainder = Substring(text)
        let tokens = currencyPrefixTokens(for: currency)

        // Skip leading whitespace and up to a few currency prefix tokens (e.g. "US$"), then check
        // whether the sign appears before any digits.
        var iterations = 0
        while iterations < 3 {
            iterations += 1
            remainder = remainder.drop(while: { $0.isWhitespace })
            if let token = tokens.first(where: { String(remainder).lowercased().hasPrefix($0) }) {
                remainder = remainder.dropFirst(token.count)
                continue
            }
            break
        }

        remainder = remainder.drop(while: { $0.isWhitespace })
        guard let first = remainder.first else { return false }
        return minusCharacters.contains(first)
    }

    // MARK: - Character helpers

    private static func asciiDigits(in text: String) -> String {
        String(text.filter { $0.isASCII && $0.isNumber })
    }

    /// Strips leading zeros; empty stays empty and all zeros collapse to a single `"0"`.
    private static func normalizeIntegerDigits(_ digits: String) -> String {
        guard !digits.isEmpty else { return "" }
        var result = digits
        while result.count > 1 && result.first == "0" {
            result.removeFirst()
        }
        return result
    }

    /// Unsigned USD normalization: digits, optional single `"."`, max 2 fractional digits, leading
    /// zeros normalized, trailing dot preserved. All other characters (including minus signs,
    /// commas, currency symbols and letters) are ignored.
    private static func normalizeUSD(_ text: String) -> String {
        var wholeDigits = ""
        var fractionDigits = ""
        var sawDot = false

        for character in text {
            if character.isASCII && character.isNumber {
                if sawDot {
                    if fractionDigits.count < 2 { fractionDigits.append(character) }
                } else {
                    wholeDigits.append(character)
                }
            } else if character == "." {
                if !sawDot { sawDot = true }
            }
            // Commas, spaces, letters, symbols and minus signs are stripped.
        }

        guard sawDot else {
            return normalizeIntegerDigits(wholeDigits)
        }

        // A lone decimal point (or separators only) becomes "0." so decimals can be typed first.
        guard !wholeDigits.isEmpty || !fractionDigits.isEmpty else {
            return "0."
        }

        let normalizedWhole = normalizeIntegerDigits(wholeDigits)
        return (normalizedWhole.isEmpty ? "0" : normalizedWhole) + "." + fractionDigits
    }

    private static func group(_ digits: String, separator: String) -> String {
        var groups: [String] = []
        let characters = Array(digits)
        var index = characters.count
        while index > 0 {
            let start = max(0, index - 3)
            groups.append(String(characters[start..<index]))
            index = start
        }
        return groups.reversed().joined(separator: separator)
    }
}
