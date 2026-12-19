import XCTest
@testable import MontraDomain

final class CurrencyInputFormatterTests: XCTestCase {

    // MARK: - IDR typing sequence

    func testIDRTypingSequence() {
        // Each keystroke appends a digit and the field reformats live.
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5", currency: .idr), "5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("50", currency: .idr), "50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("500", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000", currency: .idr), "5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("50000", currency: .idr), "50.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("500000", currency: .idr), "500.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000000", currency: .idr), "5.000.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("48290500", currency: .idr), "48.290.500")
    }

    func testIDRFormattingLiveDisplayFromGroupedTextIsStable() {
        // Re-formatting already grouped live text (what a text binding does on every keystroke)
        // keeps the same display instead of re-stripping it incorrectly.
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5.000", currency: .idr), "5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5.000.000", currency: .idr), "5.000.000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "5000", currency: .idr), "5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "5000000", currency: .idr), "5.000.000")
    }

    func testIDRBackspaceShrinksGroups() {
        // Backspace from the live text "5.000" leaves "5.00" -> raw "500" -> live "500".
        XCTAssertEqual(CurrencyInputFormatter.raw("5.00", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5.00", currency: .idr), "500")
        // Another backspace: "50".
        XCTAssertEqual(CurrencyInputFormatter.raw("50", currency: .idr), "50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("50", currency: .idr), "50")
        // Backspace mid-group from "12.345": "12.34" -> raw "1234" -> live "1.234".
        XCTAssertEqual(CurrencyInputFormatter.raw("12.34", currency: .idr), "1234")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("12.34", currency: .idr), "1.234")
    }

    // MARK: - IDR sanitizing

    func testIDRRawStripsEverythingButDigitsAndNormalizesLeadingZeros() {
        XCTAssertEqual(CurrencyInputFormatter.raw("", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.raw("0", currency: .idr), "0")
        XCTAssertEqual(CurrencyInputFormatter.raw("000", currency: .idr), "0")
        XCTAssertEqual(CurrencyInputFormatter.raw("05", currency: .idr), "5")
        XCTAssertEqual(CurrencyInputFormatter.raw("000500", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp5.000", currency: .idr), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp 48.290.500", currency: .idr), "48290500")
        XCTAssertEqual(CurrencyInputFormatter.raw("abc5.000xyz", currency: .idr), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("5,000", currency: .idr), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("5000,", currency: .idr), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("abc", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.raw("$5,000", currency: .idr), "5000")
    }

    func testIDRLiveFormatEmptyAndNonNumeric() {
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("   ", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("abc", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("Rp", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "0005", currency: .idr), "5")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "0", currency: .idr), "0")
    }

    func testIDRLeadingZeroAndZeroBehavior() {
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("0", currency: .idr), "0")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("000", currency: .idr), "0")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("05", currency: .idr), "5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("050", currency: .idr), "50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("0500", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("05000", currency: .idr), "5.000")
    }

    // MARK: - USD sanitizing and display

    func testUSDTypingSequencePreservesFractionalPartWhileTyping() {
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5", currency: .usd), "5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("50", currency: .usd), "50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("500", currency: .usd), "500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000", currency: .usd), "5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("50000", currency: .usd), "50,000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("500000", currency: .usd), "500,000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000000", currency: .usd), "5,000,000")

        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000.5", currency: .usd), "5,000.5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000.50", currency: .usd), "5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000.", currency: .usd), "5,000.")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "5000", currency: .usd), "5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "5000.5", currency: .usd), "5,000.5")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "5000.50", currency: .usd), "5,000.50")
        XCTAssertTrue(CurrencyInputFormatter.liveText(forRaw: "5000", currency: .usd).contains(".") == false)
    }

    func testUSDPastedAndDecimalPadSeparators() {
        // Pasted already-grouped text and keyboard comma grouping both sanitize correctly.
        XCTAssertEqual(CurrencyInputFormatter.raw("5,000.50", currency: .usd), "5000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5,000.50", currency: .usd), "5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5,000", currency: .usd), "5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("$5,000.50", currency: .usd), "5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000,", currency: .usd), "5,000")
        // Comma is grouping only; it never acts as a decimal separator for USD.
        XCTAssertEqual(CurrencyInputFormatter.raw("5000,5", currency: .usd), "50005")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000,5", currency: .usd), "50,005")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("5000.567", currency: .usd), "5,000.56")
        XCTAssertEqual(CurrencyInputFormatter.raw("1.2.3", currency: .usd), "1.23")
        XCTAssertEqual(CurrencyInputFormatter.raw(".5", currency: .usd), "0.5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat(".5", currency: .usd), "0.5")
    }

    func testUSDRawNormalizesLeadingZeros() {
        XCTAssertEqual(CurrencyInputFormatter.raw("", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.raw("0", currency: .usd), "0")
        XCTAssertEqual(CurrencyInputFormatter.raw("000", currency: .usd), "0")
        XCTAssertEqual(CurrencyInputFormatter.raw("05", currency: .usd), "5")
        XCTAssertEqual(CurrencyInputFormatter.raw("0005000", currency: .usd), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("0.5", currency: .usd), "0.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("00.5", currency: .usd), "0.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("05.25", currency: .usd), "5.25")
        XCTAssertEqual(CurrencyInputFormatter.raw("0.05", currency: .usd), "0.05")
        XCTAssertEqual(CurrencyInputFormatter.raw("000.00", currency: .usd), "0.00")
        XCTAssertEqual(CurrencyInputFormatter.raw("abc$5,000.50xyz", currency: .usd), "5000.50")
        XCTAssertEqual(CurrencyInputFormatter.raw("abc", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.raw("$", currency: .usd), "")
    }

    func testUSDLiveDisplayZeroAndEmpty() {
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("abc", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("0", currency: .usd), "0")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("000", currency: .usd), "0")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("05", currency: .usd), "5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("0.5", currency: .usd), "0.5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("00.5", currency: .usd), "0.5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("0.50", currency: .usd), "0.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("0.05", currency: .usd), "0.05")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "0", currency: .usd), "0")
    }

    // MARK: - liveWithSymbol

    func testLiveWithSymbol() {
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("5000", currency: .idr), "Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("5000000", currency: .idr), "Rp5.000.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("Rp5.000", currency: .idr), "Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("0", currency: .idr), "Rp0")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("abc", currency: .idr), "")

        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("5000", currency: .usd), "$5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("5000.5", currency: .usd), "$5,000.5")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("5,000.50", currency: .usd), "$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("$5,000", currency: .usd), "$5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("0", currency: .usd), "$0")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("xyz", currency: .usd), "")
    }

    // MARK: - decimal(from:)

    func testDecimalFromIDRText() {
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5.000", currency: .idr), 5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5000", currency: .idr), 5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "Rp5.000", currency: .idr), 5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "Rp 48.290.500", currency: .idr), 48_290_500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "IDR48.290.500", currency: .idr), 48_290_500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5,000", currency: .idr), 5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "0", currency: .idr), 0)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "Rp0", currency: .idr), 0)
    }

    func testDecimalFromUSDText() {
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5,000.50", currency: .usd), TestSupport.dec("5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "$5,000.50", currency: .usd), TestSupport.dec("5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5000.50", currency: .usd), TestSupport.dec("5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5000.5", currency: .usd), TestSupport.dec("5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5,000", currency: .usd), 5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "USD 1,200.00", currency: .usd), 1_200)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5000.", currency: .usd), 5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "0", currency: .usd), 0)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "0.00", currency: .usd), 0)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "$0.00", currency: .usd), 0)
    }

    func testDecimalFromCurrencyFormatterOutput() {
        for amount in [0, 999, 5_000, 48_290_500, 1_000_000_000] as [Decimal] {
            let formatted = CurrencyFormatter.format(amount, currency: .idr)
            XCTAssertEqual(CurrencyInputFormatter.decimal(from: formatted, currency: .idr), amount, "IDR \(formatted)")
        }
        for amount in ["0", "0.01", "12.34", "1200", "48290.50", "1234567.89"] {
            let value = TestSupport.dec(amount)
            let formatted = CurrencyFormatter.format(value, currency: .usd)
            XCTAssertEqual(CurrencyInputFormatter.decimal(from: formatted, currency: .usd), value, "USD \(formatted)")
        }
    }

    func testDecimalReturnsNilForEmptyOrNonNumeric() {
        for currency in Currency.allCases {
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "   ", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "abc", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "Rp", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "$", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: ".", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: ",", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "Rp abc", currency: currency))
        }
    }

    // MARK: - formatted(_:)

    func testFormattedFinalDisplay() {
        XCTAssertEqual(CurrencyInputFormatter.formatted("5.000", currency: .idr), "Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("5000", currency: .idr), "Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("Rp5.000", currency: .idr), "Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("48.290.500", currency: .idr), "Rp48.290.500")
        XCTAssertEqual(CurrencyInputFormatter.formatted("0", currency: .idr), "Rp0")

        XCTAssertEqual(CurrencyInputFormatter.formatted("5000", currency: .usd), "$5,000.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("5000.5", currency: .usd), "$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("5,000.50", currency: .usd), "$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("$5,000", currency: .usd), "$5,000.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("$5,000.5", currency: .usd), "$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("5000.", currency: .usd), "$5,000.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("0", currency: .usd), "$0.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("0.5", currency: .usd), "$0.50")
    }

    func testFormattedReturnsNilWhenNoValueSoPlaceholderCanShow() {
        for currency in Currency.allCases {
            XCTAssertNil(CurrencyInputFormatter.formatted("", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted("   ", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted("abc", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted("Rp", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted("$", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted(".", currency: currency))
        }
    }

    // MARK: - Pipeline consistency

    func testLiveFormatMatchesRawThenLiveText() {
        let samples: [(String, Currency)] = [
            ("5.000", .idr), ("Rp 5.000", .idr), ("abc", .idr), ("", .idr), ("0", .idr), ("05000", .idr),
            ("5,000.50", .usd), ("$5,000.5", .usd), ("5000.", .usd), ("abc", .usd), ("", .usd), ("0", .usd), ("00.5", .usd),
        ]
        for (text, currency) in samples {
            let raw = CurrencyInputFormatter.raw(text, currency: currency)
            XCTAssertEqual(
                CurrencyInputFormatter.liveFormat(text, currency: currency),
                CurrencyInputFormatter.liveText(forRaw: raw, currency: currency),
                "\(text) \(currency)"
            )
        }
    }

    // MARK: - Negative input: raw

    func testNegativeIDRRawPreservesLeadingMinus() {
        XCTAssertEqual(CurrencyInputFormatter.raw("-500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("−500", currency: .idr), "-500") // U+2212
        XCTAssertEqual(CurrencyInputFormatter.raw("–500", currency: .idr), "-500") // en dash
        XCTAssertEqual(CurrencyInputFormatter.raw("  -5.000  ", currency: .idr), "-5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("-5.000", currency: .idr), "-5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("-Rp500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("-Rp 1.450.000", currency: .idr), "-1450000")
        XCTAssertEqual(CurrencyInputFormatter.raw("-Rp1.450.000", currency: .idr), "-1450000")
        XCTAssertEqual(CurrencyInputFormatter.raw("−Rp48.290.500", currency: .idr), "-48290500")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp-500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp -1.450.000", currency: .idr), "-1450000")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp−500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("IDR -500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("-000", currency: .idr), "-0")
        XCTAssertEqual(CurrencyInputFormatter.raw("-05", currency: .idr), "-5")
        XCTAssertEqual(CurrencyInputFormatter.raw("-000500", currency: .idr), "-500")
    }

    func testNegativeUSDRawPreservesLeadingMinusAndFractionRules() {
        XCTAssertEqual(CurrencyInputFormatter.raw("-500", currency: .usd), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("−500", currency: .usd), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("–500.5", currency: .usd), "-500.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("-$5,000.50", currency: .usd), "-5000.50")
        XCTAssertEqual(CurrencyInputFormatter.raw("$-5,000.50", currency: .usd), "-5000.50")
        XCTAssertEqual(CurrencyInputFormatter.raw(" -$ 5,000.5 ", currency: .usd), "-5000.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("USD -5,000.50", currency: .usd), "-5000.50")
        XCTAssertEqual(CurrencyInputFormatter.raw("−$5,000.50", currency: .usd), "-5000.50")
        XCTAssertEqual(CurrencyInputFormatter.raw("-5000.", currency: .usd), "-5000.")
        XCTAssertEqual(CurrencyInputFormatter.raw("-$5,000.", currency: .usd), "-5000.")
        XCTAssertEqual(CurrencyInputFormatter.raw("-.5", currency: .usd), "-0.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("-0.5", currency: .usd), "-0.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("-00.5", currency: .usd), "-0.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("-00.50", currency: .usd), "-0.50")
        XCTAssertEqual(CurrencyInputFormatter.raw("-05", currency: .usd), "-5")
        XCTAssertEqual(CurrencyInputFormatter.raw("-5000.567", currency: .usd), "-5000.56")
        XCTAssertEqual(CurrencyInputFormatter.raw("-000", currency: .usd), "-0")
        XCTAssertEqual(CurrencyInputFormatter.raw("-$", currency: .usd), "-")
    }

    func testMinusIsOnlyKeptInALeadingSignPosition() {
        // Embedded or trailing minus characters are stray and stripped; the value stays positive.
        XCTAssertEqual(CurrencyInputFormatter.raw("5-000", currency: .idr), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("500-", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.raw("5−000", currency: .idr), "5000")
        XCTAssertEqual(CurrencyInputFormatter.raw("5-00.5", currency: .usd), "500.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("500.00-", currency: .usd), "500.00")
        XCTAssertEqual(CurrencyInputFormatter.raw("abc-500", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.raw("5.000-", currency: .idr), "5000")
        // Only one leading minus is kept; extra stray signs are stripped.
        XCTAssertEqual(CurrencyInputFormatter.raw("--500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("-+500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.raw("-5-0.5", currency: .usd), "-50.5")
        XCTAssertEqual(CurrencyInputFormatter.raw("−5−00", currency: .idr), "-500")
        // A minus that is neither leading nor directly after the leading currency prefix is stray.
        XCTAssertEqual(CurrencyInputFormatter.raw("+-500", currency: .idr), "500")
        XCTAssertEqual(CurrencyInputFormatter.raw("Rp5-00", currency: .idr), "500")
    }

    func testLoneMinusAndSignOnlyInputs() {
        for currency in Currency.allCases {
            XCTAssertEqual(CurrencyInputFormatter.raw("-", currency: currency), "-")
            XCTAssertEqual(CurrencyInputFormatter.raw("−", currency: currency), "-")
            XCTAssertEqual(CurrencyInputFormatter.raw("  -  ", currency: currency), "-")
            XCTAssertEqual(CurrencyInputFormatter.liveFormat("-", currency: currency), "-")
            XCTAssertEqual(CurrencyInputFormatter.liveFormat("−", currency: currency), "-")
            XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-", currency: currency), "-")
            XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "−", currency: currency), "-")
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "-", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: "−", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.decimal(from: " - ", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted("-", currency: currency))
            XCTAssertNil(CurrencyInputFormatter.formatted("−", currency: currency))
        }
        XCTAssertEqual(CurrencyInputFormatter.raw("-$", currency: .usd), "-")
        XCTAssertEqual(CurrencyInputFormatter.raw("-Rp", currency: .idr), "-")
        XCTAssertEqual(CurrencyInputFormatter.raw("-Rp ", currency: .idr), "-")
        XCTAssertNil(CurrencyInputFormatter.decimal(from: "-Rp", currency: .idr))
        XCTAssertNil(CurrencyInputFormatter.decimal(from: "-$", currency: .usd))
        XCTAssertNil(CurrencyInputFormatter.decimal(from: "-Rp", currency: .usd))
        XCTAssertNil(CurrencyInputFormatter.decimal(from: "-abc", currency: .idr))
        XCTAssertNil(CurrencyInputFormatter.formatted("-Rp", currency: .idr))
        XCTAssertNil(CurrencyInputFormatter.formatted("-$", currency: .usd))
        XCTAssertNil(CurrencyInputFormatter.formatted("-abc", currency: .idr))
        // Sign-only display keeps the sign (and symbol for symbol fields) so typing can continue.
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-", currency: .idr), "-Rp")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-", currency: .usd), "-$")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-Rp", currency: .idr), "-Rp")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-$", currency: .usd), "-$")
        // Minus followed by a decimal point is an in-progress negative decimal ("0.").
        XCTAssertEqual(CurrencyInputFormatter.raw("-.", currency: .usd), "-0.")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-.", currency: .usd), "-0.")
        XCTAssertNil(CurrencyInputFormatter.decimal(from: "-.", currency: .usd))
        XCTAssertNil(CurrencyInputFormatter.formatted("-.", currency: .usd))
    }

    // MARK: - Negative input: live display

    func testNegativeIDRTypingAndLiveFormatting() {
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-", currency: .idr), "-")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5", currency: .idr), "-5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-50", currency: .idr), "-50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000", currency: .idr), "-5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-50000", currency: .idr), "-50.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-500000", currency: .idr), "-500.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000000", currency: .idr), "-5.000.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-Rp5.000", currency: .idr), "-5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-Rp 48.290.500", currency: .idr), "-48.290.500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("Rp-5.000", currency: .idr), "-5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("−5.000", currency: .idr), "-5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-5000", currency: .idr), "-5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-5000000", currency: .idr), "-5.000.000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-500", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-0", currency: .idr), "-0")

        // Backspace from "-5.000" leaves "-5.00" -> raw "-500" -> live "-500".
        XCTAssertEqual(CurrencyInputFormatter.raw("-5.00", currency: .idr), "-500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5.00", currency: .idr), "-500")
        // Typing "-500" then appending digits keeps grouping between minus and digits.
        XCTAssertEqual(CurrencyInputFormatter.liveFormat(" -Rp  1.450.000 ", currency: .idr), "-1.450.000")
    }

    func testNegativeUSDTypingAndLiveFormatting() {
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-", currency: .usd), "-")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5", currency: .usd), "-5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-500", currency: .usd), "-500")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000", currency: .usd), "-5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-50000", currency: .usd), "-50,000")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000.", currency: .usd), "-5,000.")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000.5", currency: .usd), "-5,000.5")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000.50", currency: .usd), "-5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-$5,000.50", currency: .usd), "-5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("$-5,000.50", currency: .usd), "-5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("−$5,000", currency: .usd), "-5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-5000", currency: .usd), "-5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-5000.50", currency: .usd), "-5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-5000.", currency: .usd), "-5,000.")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-.5", currency: .usd), "-0.5")
        XCTAssertEqual(CurrencyInputFormatter.liveText(forRaw: "-", currency: .usd), "-")
        // No decimal grouping while typing whole numbers, minus stays in front.
        XCTAssertFalse(CurrencyInputFormatter.liveText(forRaw: "-5000", currency: .usd).contains("."))
        XCTAssertEqual(CurrencyInputFormatter.liveFormat(" -$ 5,000.50 ", currency: .usd), "-5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("-5000.567", currency: .usd), "-5,000.56")
        XCTAssertEqual(CurrencyInputFormatter.liveFormat("−0.50", currency: .usd), "-0.50")
    }

    func testLiveWithSymbolPlacesMinusBeforeSymbol() {
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-500", currency: .idr), "-Rp500")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-5000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-Rp5.000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("Rp-5.000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("−5000000", currency: .idr), "-Rp5.000.000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-Rp 48.290.500", currency: .idr), "-Rp48.290.500")

        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-500", currency: .usd), "-$500")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-5000", currency: .usd), "-$5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-5000.50", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-$5,000", currency: .usd), "-$5,000")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-$5,000.50", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("$-5,000.50", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("−5000.5", currency: .usd), "-$5,000.5")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("-5000.", currency: .usd), "-$5,000.")

        // Empty input still returns ""; embedded/stray minus does not create a negative display.
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("", currency: .idr), "")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("", currency: .usd), "")
        XCTAssertEqual(CurrencyInputFormatter.liveWithSymbol("500-", currency: .idr), "Rp500")
    }

    // MARK: - Negative input: decimal and formatted

    func testDecimalFromNegativeIDRText() {
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-500", currency: .idr), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "−500", currency: .idr), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-5.000", currency: .idr), -5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-5000", currency: .idr), -5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-Rp500", currency: .idr), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "Rp-500", currency: .idr), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-Rp1.450.000", currency: .idr), -1_450_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "Rp -1.450.000", currency: .idr), -1_450_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "−Rp48.290.500", currency: .idr), -48_290_500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "−48.290.500", currency: .idr), -48_290_500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "IDR -500", currency: .idr), -500)
        // Stray/embedded minus stays positive.
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "500-", currency: .idr), 500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5-000", currency: .idr), 5_000)
    }

    func testDecimalFromNegativeUSDText() {
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-500", currency: .usd), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "−500", currency: .usd), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-500.00", currency: .usd), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-$500.00", currency: .usd), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "$-500.00", currency: .usd), -500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-$5,000.50", currency: .usd), TestSupport.dec("-5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "$-5,000.50", currency: .usd), TestSupport.dec("-5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "−$5,000.50", currency: .usd), TestSupport.dec("-5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-5,000.50", currency: .usd), TestSupport.dec("-5000.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-5000.", currency: .usd), -5_000)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-0.5", currency: .usd), TestSupport.dec("-0.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-.5", currency: .usd), TestSupport.dec("-0.5"))
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "USD -1,200.00", currency: .usd), -1_200)
        // Negative zero collapses to zero.
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-0", currency: .usd), 0)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-0.00", currency: .usd), 0)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "-0", currency: .idr), 0)
        // Stray/embedded minus stays positive.
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "500.00-", currency: .usd), 500)
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: "5-000", currency: .usd), 5_000)
    }

    func testDecimalRoundTripsNegativeCurrencyFormatterOutput() {
        let idr = CurrencyFormatter.format(-1_450_000, currency: .idr)
        XCTAssertEqual(idr, "-Rp1.450.000")
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: idr, currency: .idr), -1_450_000)

        let usd = CurrencyFormatter.format(-500, currency: .usd)
        XCTAssertEqual(usd, "-$500.00")
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: usd, currency: .usd), -500)

        let usdCents = CurrencyFormatter.format(TestSupport.dec("-1234.5"), currency: .usd)
        XCTAssertEqual(usdCents, "-$1,234.50")
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: usdCents, currency: .usd), TestSupport.dec("-1234.5"))

        let idrBig = CurrencyFormatter.format(-48_290_500, currency: .idr)
        XCTAssertEqual(idrBig, "-Rp48.290.500")
        XCTAssertEqual(CurrencyInputFormatter.decimal(from: idrBig, currency: .idr), -48_290_500)
    }

    func testFormattedForNegativeValues() {
        XCTAssertEqual(CurrencyInputFormatter.formatted("-500", currency: .idr), "-Rp500")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-5.000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-Rp5.000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("Rp-5.000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-5000", currency: .idr), "-Rp5.000")
        XCTAssertEqual(CurrencyInputFormatter.formatted("−48.290.500", currency: .idr), "-Rp48.290.500")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-1.450.000", currency: .idr), "-Rp1.450.000")

        XCTAssertEqual(CurrencyInputFormatter.formatted("-500", currency: .usd), "-$500.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-5000", currency: .usd), "-$5,000.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-5000.5", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-5000.50", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-$5,000.50", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("−5000.5", currency: .usd), "-$5,000.50")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-5000.", currency: .usd), "-$5,000.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-0.5", currency: .usd), "-$0.50")

        // Negative zero formats as plain zero (no "-Rp0" / "-$0.00").
        XCTAssertEqual(CurrencyInputFormatter.formatted("-0", currency: .idr), "Rp0")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-0", currency: .usd), "$0.00")
        XCTAssertEqual(CurrencyInputFormatter.formatted("-0.00", currency: .usd), "$0.00")
    }

    // MARK: - Negative input: pipeline idempotence

    func testLiveFormatIsIdempotentForNegativesAndPositives() {
        let samples: [(input: String, currency: Currency, expected: String)] = [
            ("-500", .idr, "-500"),
            ("-5.000", .idr, "-5.000"),
            ("-Rp5.000", .idr, "-5.000"),
            ("Rp-5.000", .idr, "-5.000"),
            ("−48.290.500", .idr, "-48.290.500"),
            (" -Rp 48.290.500 ", .idr, "-48.290.500"),
            ("-", .idr, "-"),
            ("-5,000.50", .usd, "-5,000.50"),
            ("-$5,000.50", .usd, "-5,000.50"),
            ("$-5,000.50", .usd, "-5,000.50"),
            ("−5000.50", .usd, "-5,000.50"),
            ("−5000.", .usd, "-5,000."),
            ("-5000", .usd, "-5,000"),
            ("-", .usd, "-"),
            ("5.000", .idr, "5.000"),
            ("Rp5.000", .idr, "5.000"),
            ("5,000.50", .usd, "5,000.50"),
            ("$5,000", .usd, "5,000"),
        ]
        for sample in samples {
            let once = CurrencyInputFormatter.liveFormat(sample.input, currency: sample.currency)
            let twice = CurrencyInputFormatter.liveFormat(once, currency: sample.currency)
            let fromRaw = CurrencyInputFormatter.liveText(
                forRaw: CurrencyInputFormatter.raw(sample.input, currency: sample.currency),
                currency: sample.currency
            )
            XCTAssertEqual(once, sample.expected, "liveFormat(\(sample.input))")
            XCTAssertEqual(twice, once, "idempotence for \(sample.input) \(sample.currency)")
            XCTAssertEqual(fromRaw, once, "raw/liveText pipeline for \(sample.input) \(sample.currency)")
        }
    }
}
