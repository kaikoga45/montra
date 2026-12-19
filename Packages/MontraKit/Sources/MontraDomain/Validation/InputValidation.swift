import Foundation

/// Pure input validation helpers shared by the store and feature forms.
/// Validation functions return a user-facing message, or `nil` when the input is valid.
public enum InputValidation {

    /// Trims leading and trailing whitespace and newlines.
    public static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Profile name validation. Returns `"Name can't be empty."` for an empty trimmed name.
    public static func validateProfileName(_ name: String) -> String? {
        trimmed(name).isEmpty ? "Name can't be empty." : nil
    }

    /// Category name validation. Returns `"Name can't be empty."` for an empty trimmed name.
    public static func validateCategoryName(_ name: String) -> String? {
        trimmed(name).isEmpty ? "Name can't be empty." : nil
    }

    /// Transaction amounts must be strictly greater than zero.
    public static func isValidAmount(_ amount: Decimal) -> Bool {
        amount > 0
    }

    /// Validation message for a transaction amount, or nil when valid.
    public static func validateAmount(_ amount: Decimal) -> String? {
        isValidAmount(amount) ? nil : "Enter an amount greater than zero."
    }

    /// Opening balances may be zero but never negative.
    public static func isValidOpeningBalance(_ balance: Decimal) -> Bool {
        balance >= 0
    }

    /// Validation message for an opening balance, or nil when valid.
    public static func validateOpeningBalance(_ balance: Decimal) -> String? {
        isValidOpeningBalance(balance) ? nil : "Opening balance can't be negative."
    }
}
