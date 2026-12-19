import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - TxFormat

/// Shared date, currency and kind helpers used by the Transactions, Editor and Breakdown features.
enum TxFormat {

    // MARK: - Formatters

    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private static let monthDayFormatter = makeFormatter("MMM d")
    private static let fullDateFormatter = makeFormatter("MMM d, yyyy")
    private static let monthYearFormatter = makeFormatter("MMM yyyy")
    private static let monthNameFormatter = makeFormatter("MMMM")
    private static let monthShortFormatter = makeFormatter("MMM")
    private static let yearFormatter = makeFormatter("yyyy")

    private static func makeFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = posixLocale
        formatter.calendar = Calendar.current
        formatter.dateFormat = format
        return formatter
    }

    // MARK: - Dates

    /// Day-section header: `Today` for the current day, otherwise `Dec 12`. Callers uppercase it.
    static func dayHeader(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        return monthDayFormatter.string(from: date)
    }

    static func monthDay(_ date: Date) -> String {
        monthDayFormatter.string(from: date)
    }

    static func fullDate(_ date: Date) -> String {
        fullDateFormatter.string(from: date)
    }

    static func monthYear(_ date: Date) -> String {
        monthYearFormatter.string(from: date)
    }

    static func monthName(_ date: Date) -> String {
        monthNameFormatter.string(from: date)
    }

    static func monthShort(_ date: Date) -> String {
        monthShortFormatter.string(from: date)
    }

    static func year(_ date: Date) -> String {
        yearFormatter.string(from: date)
    }

    /// Compact range label for the Breakdown pill, e.g. `Dec 1 – Dec 31, 2026`.
    static func dateRangePill(_ range: DateRange, calendar: Calendar = .current) -> String {
        let sameYear = calendar.component(.year, from: range.start) == calendar.component(.year, from: range.end)
        let sameMonth = sameYear && calendar.component(.month, from: range.start) == calendar.component(.month, from: range.end)
        let sameDay = sameMonth && calendar.component(.day, from: range.start) == calendar.component(.day, from: range.end)
        if sameDay {
            return fullDate(range.end)
        }
        if sameYear {
            return "\(monthDay(range.start)) – \(monthDay(range.end)), \(year(range.end))"
        }
        return "\(fullDate(range.start)) – \(fullDate(range.end))"
    }

    // MARK: - Currency

    static func currencySymbol(for currency: Currency) -> String {
        switch currency {
        case .idr: return "Rp"
        case .usd: return "$"
        }
    }

    /// Grouped live text used to prefill the editor amount field, without the currency symbol:
    /// IDR `500.000`, USD `1,200.00`.
    static func editingAmountText(for amount: Decimal, currency: Currency) -> String {
        CurrencyInputFormatter.liveFormat(
            CurrencyFormatter.format(amount, currency: currency),
            currency: currency
        )
    }

    /// Signed amount for a transaction from the source profile's perspective:
    /// income `+`, expense `-`, transfer `-` (outflow).
    static func signedAmount(for transaction: MontraDomain.Transaction, currency: Currency) -> String {
        switch transaction.kind {
        case .income:
            return CurrencyFormatter.signed(transaction.amount, currency: currency)
        case .expense, .transfer:
            return CurrencyFormatter.signed(-transaction.amount, currency: currency)
        }
    }

    /// Signed amount for a breakdown row: expenses show `-`, income shows `+`.
    static func signedAmount(for row: BreakdownRow, kind: CategoryKind, currency: Currency) -> String {
        switch kind {
        case .expense:
            return CurrencyFormatter.signed(-row.amount, currency: currency)
        case .income:
            return CurrencyFormatter.signed(row.amount, currency: currency)
        }
    }

    /// Signed magnitude for a category total: expenses show `-`, income shows `+`.
    static func signedTotal(_ total: Decimal, kind: CategoryKind, currency: Currency) -> String {
        switch kind {
        case .expense:
            return CurrencyFormatter.signed(-total, currency: currency)
        case .income:
            return CurrencyFormatter.signed(total, currency: currency)
        }
    }

    // MARK: - Kinds

    static func categoryKind(for kind: TransactionKind) -> CategoryKind? {
        switch kind {
        case .income: return .income
        case .expense: return .expense
        case .transfer: return nil
        }
    }

    static func kindColor(for kind: TransactionKind) -> Color {
        switch kind {
        case .income: return MontraColor.green
        case .expense: return MontraColor.red
        case .transfer: return MontraColor.label
        }
    }

    // MARK: - Text

    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// True when `details` should be shown as the optional third row line.
    static func showsDetails(_ transaction: MontraDomain.Transaction) -> Bool {
        let details = trimmed(transaction.details)
        guard !details.isEmpty else { return false }
        let title = trimmed(transaction.title)
        return details.compare(title, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
    }
}
