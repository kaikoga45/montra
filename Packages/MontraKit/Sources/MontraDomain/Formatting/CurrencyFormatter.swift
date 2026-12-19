import Foundation

/// Single source of truth for money formatting and parsing.
/// - IDR: `Rp48.290.500` (dot thousands, no decimals), negative `-Rp1.450.000`.
/// - USD: `$48,290.50` (comma thousands, two decimals), negative `-$500.00`.
/// The negative sign always precedes the currency symbol.
public enum CurrencyFormatter {

    // MARK: - Format

    /// Formats an amount with its currency symbol. Negative signs precede the symbol.
    public static func format(_ amount: Decimal, currency: Currency) -> String {
        let spec = Specification(currency: currency)
        var scaled = magnitude(of: amount) * spec.scaleMultiplier
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let isNegative = amount < 0 && rounded != 0
        return string(roundedScaled: rounded, negative: isNegative, spec: spec)
    }

    /// Formats an amount with an explicit leading sign for non-zero values:
    /// `+Rp6.800.000`, `-Rp84.200`, `+$1,200.00`. Zero is formatted without a sign.
    public static func signed(_ amount: Decimal, currency: Currency) -> String {
        let zeroString = format(0, currency: currency)
        if amount > 0 {
            let formatted = format(amount, currency: currency)
            return formatted == zeroString ? formatted : "+" + formatted
        }
        if amount < 0 {
            let formatted = format(amount, currency: currency)
            return formatted == zeroString ? zeroString : formatted
        }
        return zeroString
    }

    /// Formats the absolute value of an amount.
    public static func abs(_ amount: Decimal, currency: Currency) -> String {
        format(magnitude(of: amount), currency: currency)
    }

    // MARK: - Parse

    /// Parses user-entered currency text. Accepts the currency symbol or code in prefix or suffix
    /// position, an optional leading sign, and the currency's grouping/decimal separators.
    /// Returns `nil` when the text is empty, contains invalid characters, or names the other currency.
    public static func parse(_ text: String, currency: Currency) -> Decimal? {
        let spec = Specification(currency: currency)
        var working = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !working.isEmpty else { return nil }
        working = working
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard !working.isEmpty else { return nil }

        let foreignTokens = Specification.allCases
            .filter { $0.currency != currency }
            .flatMap { $0.tokens }
        let ownTokens = spec.tokens

        var negative = false
        var sawSign = false

        // Strip prefix sign / currency tokens in any order (e.g. "-Rp", "Rp-", "Rp ", "$-", "US$").
        // More than one sign is rejected ("--Rp500").
        var didStrip = true
        while didStrip && !working.isEmpty {
            didStrip = false
            let lowered = working.lowercased()
            if working.hasPrefix("-") || working.hasPrefix("\u{2212}") {
                if sawSign { return nil }
                sawSign = true
                negative = true
                working.removeFirst()
                didStrip = true
                continue
            }
            if working.hasPrefix("+") {
                if sawSign { return nil }
                sawSign = true
                working.removeFirst()
                didStrip = true
                continue
            }
            if let token = ownTokens.first(where: { lowered.hasPrefix($0) }) {
                working.removeFirst(token.count)
                didStrip = true
                continue
            }
            if foreignTokens.contains(where: { lowered.hasPrefix($0) }) {
                return nil
            }
        }

        // Strip suffix currency tokens (e.g. "1.200.000 Rp", "100 USD").
        didStrip = true
        while didStrip && !working.isEmpty {
            didStrip = false
            let lowered = working.lowercased()
            if let token = ownTokens.first(where: { lowered.hasSuffix($0) }) {
                working.removeLast(token.count)
                didStrip = true
                continue
            }
            if foreignTokens.contains(where: { lowered.hasSuffix($0) }) {
                return nil
            }
        }

        guard !working.isEmpty else { return nil }
        guard working.contains(where: { $0.isNumber }) else { return nil }
        guard working.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," }) else { return nil }

        guard let normalized = normalizeSeparators(working, currency: currency) else { return nil }
        guard !normalized.isEmpty, normalized.contains(where: { $0.isNumber }) else { return nil }
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        let result = negative ? -value : value
        return result == 0 ? 0 : result
    }

    // MARK: - Helpers

    private static func magnitude(of amount: Decimal) -> Decimal {
        amount < 0 ? -amount : amount
    }

    private static func normalizeSeparators(_ text: String, currency: Currency) -> String? {
        switch currency {
        case .idr:
            // Dots are thousands grouping. A single comma followed by 1-2 digits is a decimal comma.
            var result = text.replacingOccurrences(of: ".", with: "")
            let commaCount = result.filter { $0 == "," }.count
            if commaCount == 1, let commaIndex = result.firstIndex(of: ",") {
                let fraction = result[result.index(after: commaIndex)...]
                if (1...2).contains(fraction.count) && fraction.allSatisfy({ $0.isNumber }) {
                    result = result.replacingOccurrences(of: ",", with: ".")
                } else {
                    result = result.replacingOccurrences(of: ",", with: "")
                }
            } else {
                result = result.replacingOccurrences(of: ",", with: "")
            }
            return result
        case .usd:
            // Commas are thousands grouping. At most one dot is allowed as the decimal separator.
            let result = text.replacingOccurrences(of: ",", with: "")
            if result.filter({ $0 == "." }).count > 1 { return nil }
            return result
        }
    }

    private static func string(roundedScaled: Decimal, negative: Bool, spec: Specification) -> String {
        let rawDigits = NSDecimalNumber(decimal: roundedScaled).stringValue
        let onlyDigits = rawDigits.filter { $0.isNumber }
        var digits = onlyDigits.isEmpty ? "0" : onlyDigits

        var fraction = ""
        if spec.fractionDigits > 0 {
            if digits.count <= spec.fractionDigits {
                digits = String(repeating: "0", count: spec.fractionDigits - digits.count + 1) + digits
            }
            let splitIndex = digits.index(digits.endIndex, offsetBy: -spec.fractionDigits)
            fraction = String(digits[splitIndex...])
            digits = String(digits[..<splitIndex])
        }

        let grouped = group(digits, separator: spec.groupingSeparator)
        var output = ""
        if negative { output += "-" }
        output += spec.symbol
        output += grouped
        if spec.fractionDigits > 0 {
            output += spec.decimalSeparator
            output += fraction
        }
        return output
    }

    private static func group(_ digits: String, separator: String) -> String {
        var groups: [String] = []
        var characters = Array(digits)
        if characters.isEmpty { characters = ["0"] }
        var index = characters.count
        while index > 0 {
            let start = max(0, index - 3)
            groups.append(String(characters[start..<index]))
            index = start
        }
        return groups.reversed().joined(separator: separator)
    }

    private struct Specification {
        let currency: Currency
        let symbol: String
        let fractionDigits: Int
        let groupingSeparator: String
        let decimalSeparator: String
        /// Tokens (lowercased) that may surround an amount for this currency.
        let tokens: [String]

        var scaleMultiplier: Decimal {
            var result = Decimal(1)
            for _ in 0..<fractionDigits { result *= 10 }
            return result
        }

        static let allCases: [Specification] = [
            Specification(currency: .idr, symbol: "Rp", fractionDigits: 0, groupingSeparator: ".", decimalSeparator: ",", tokens: ["rp", "idr"]),
            Specification(currency: .usd, symbol: "$", fractionDigits: 2, groupingSeparator: ",", decimalSeparator: ".", tokens: ["us$", "usd", "$"]),
        ]

        init(currency: Currency) {
            self = Specification.allCases.first(where: { $0.currency == currency }) ?? Specification.allCases[0]
        }

        init(currency: Currency, symbol: String, fractionDigits: Int, groupingSeparator: String, decimalSeparator: String, tokens: [String]) {
            self.currency = currency
            self.symbol = symbol
            self.fractionDigits = fractionDigits
            self.groupingSeparator = groupingSeparator
            self.decimalSeparator = decimalSeparator
            self.tokens = tokens
        }
    }
}
