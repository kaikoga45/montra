import Foundation
import MontraDomain

// MARK: - ProfileOpeningBalanceParser

/// Live formatting, parsing and validation for the opening balance fields in the profile forms.
/// Money rules are delegated to `CurrencyInputFormatter` and `CurrencyFormatter`.
enum ProfileOpeningBalanceParser {

    /// Parses displayed or live-formatted text (e.g. `Rp5.000`, `$5,000.50`) in the app currency.
    /// Returns `nil` when the text is not a valid amount.
    static func balance(from text: String, currency: Currency) -> Decimal? {
        if let value = CurrencyInputFormatter.decimal(from: text, currency: currency) {
            return value
        }
        return CurrencyFormatter.parse(text, currency: currency)
    }

    /// A valid opening balance parses successfully and is greater than or equal to zero.
    static func isValid(_ text: String, currency: Currency) -> Bool {
        guard let value = balance(from: text, currency: currency) else { return false }
        return InputValidation.isValidOpeningBalance(value)
    }

    /// Live text shown while typing: grouped digits with the currency symbol
    /// (e.g. `Rp5.000`, `$5,000.50`). Empty input stays empty so the placeholder shows.
    static func liveText(_ text: String, currency: Currency) -> String {
        guard !text.isEmpty else { return "" }
        return CurrencyInputFormatter.liveWithSymbol(text, currency: currency)
    }

    /// Final display text after editing ends (e.g. `Rp5.000`, `$5,000.00`), or `nil` when the
    /// text is empty or not a valid non-negative amount so invalid input stays visible.
    static func finalizedText(from text: String, currency: Currency) -> String? {
        guard let value = balance(from: text, currency: currency),
              InputValidation.isValidOpeningBalance(value) else { return nil }
        let raw = CurrencyInputFormatter.raw(text, currency: currency)
        guard !raw.isEmpty else { return nil }
        return CurrencyInputFormatter.formatted(raw, currency: currency)
    }

    /// Reformats the current field text when the app currency changes while the form is open.
    static func convertedText(_ text: String, from oldCurrency: Currency, to newCurrency: Currency) -> String {
        guard !text.isEmpty else { return "" }
        if let value = balance(from: text, currency: oldCurrency) {
            return CurrencyFormatter.format(value, currency: newCurrency)
        }
        let raw = CurrencyInputFormatter.raw(text, currency: oldCurrency)
        guard !raw.isEmpty else { return "" }
        return CurrencyInputFormatter.liveWithSymbol(raw, currency: newCurrency)
    }
}
