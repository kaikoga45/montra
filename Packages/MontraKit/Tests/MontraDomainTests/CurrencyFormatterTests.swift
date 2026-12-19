import XCTest
@testable import MontraDomain

final class CurrencyFormatterTests: XCTestCase {

    // MARK: - IDR formatting

    func testIDRFormatUsesDotThousandsAndNoDecimals() {
        XCTAssertEqual(CurrencyFormatter.format(48_290_500, currency: .idr), "Rp48.290.500")
        XCTAssertEqual(CurrencyFormatter.format(1_450_000, currency: .idr), "Rp1.450.000")
        XCTAssertEqual(CurrencyFormatter.format(999, currency: .idr), "Rp999")
        XCTAssertEqual(CurrencyFormatter.format(1_000, currency: .idr), "Rp1.000")
        XCTAssertEqual(CurrencyFormatter.format(0, currency: .idr), "Rp0")
    }

    func testIDRFormatRoundsDecimalsAndPlacesNegativeSignBeforeSymbol() {
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("1234.5"), currency: .idr), "Rp1.235")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("999.4"), currency: .idr), "Rp999")
        XCTAssertEqual(CurrencyFormatter.format(-1_450_000, currency: .idr), "-Rp1.450.000")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("-0.4"), currency: .idr), "Rp0")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("-84.2"), currency: .idr), "-Rp84")
    }

    // MARK: - USD formatting

    func testUSDFormatUsesCommaThousandsAndTwoDecimals() {
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("48290.5"), currency: .usd), "$48,290.50")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("1200"), currency: .usd), "$1,200.00")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("0"), currency: .usd), "$0.00")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("1234567.891"), currency: .usd), "$1,234,567.89")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("1234567.894"), currency: .usd), "$1,234,567.89")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("1.005"), currency: .usd), "$1.01")
    }

    func testUSDFormatNegativeSignBeforeSymbol() {
        XCTAssertEqual(CurrencyFormatter.format(-500, currency: .usd), "-$500.00")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("-1234.5"), currency: .usd), "-$1,234.50")
        XCTAssertEqual(CurrencyFormatter.format(TestSupport.dec("-0.004"), currency: .usd), "$0.00")
    }

    // MARK: - Signed

    func testSignedFormatting() {
        XCTAssertEqual(CurrencyFormatter.signed(6_800_000, currency: .idr), "+Rp6.800.000")
        XCTAssertEqual(CurrencyFormatter.signed(-84_200, currency: .idr), "-Rp84.200")
        XCTAssertEqual(CurrencyFormatter.signed(0, currency: .idr), "Rp0")
        XCTAssertEqual(CurrencyFormatter.signed(TestSupport.dec("1200"), currency: .usd), "+$1,200.00")
        XCTAssertEqual(CurrencyFormatter.signed(TestSupport.dec("-500"), currency: .usd), "-$500.00")
        XCTAssertEqual(CurrencyFormatter.signed(TestSupport.dec("0"), currency: .usd), "$0.00")
        XCTAssertEqual(CurrencyFormatter.signed(TestSupport.dec("0.001"), currency: .usd), "$0.00")
    }

    // MARK: - Absolute

    func testAbsFormatting() {
        XCTAssertEqual(CurrencyFormatter.abs(-1_450_000, currency: .idr), "Rp1.450.000")
        XCTAssertEqual(CurrencyFormatter.abs(1_450_000, currency: .idr), "Rp1.450.000")
        XCTAssertEqual(CurrencyFormatter.abs(TestSupport.dec("-500"), currency: .usd), "$500.00")
        XCTAssertEqual(CurrencyFormatter.abs(TestSupport.dec("0"), currency: .usd), "$0.00")
    }

    // MARK: - Parsing

    func testParseIDR() {
        XCTAssertEqual(CurrencyFormatter.parse("Rp48.290.500", currency: .idr), 48_290_500)
        XCTAssertEqual(CurrencyFormatter.parse("-Rp1.450.000", currency: .idr), -1_450_000)
        XCTAssertEqual(CurrencyFormatter.parse("Rp-1.450.000", currency: .idr), -1_450_000)
        XCTAssertEqual(CurrencyFormatter.parse("Rp 1.200.000", currency: .idr), 1_200_000)
        XCTAssertEqual(CurrencyFormatter.parse("48290500", currency: .idr), 48_290_500)
        XCTAssertEqual(CurrencyFormatter.parse("+Rp6.800.000", currency: .idr), 6_800_000)
        XCTAssertEqual(CurrencyFormatter.parse("IDR 1.000", currency: .idr), 1_000)
        XCTAssertEqual(CurrencyFormatter.parse("Rp1.200.000,50", currency: .idr), TestSupport.dec("1200000.50"))
        XCTAssertEqual(CurrencyFormatter.parse("Rp0", currency: .idr), 0)
    }

    func testParseUSD() {
        XCTAssertEqual(CurrencyFormatter.parse("$48,290.50", currency: .usd), TestSupport.dec("48290.50"))
        XCTAssertEqual(CurrencyFormatter.parse("-$500.00", currency: .usd), -500)
        XCTAssertEqual(CurrencyFormatter.parse("$-500.00", currency: .usd), -500)
        XCTAssertEqual(CurrencyFormatter.parse("$1,200", currency: .usd), 1_200)
        XCTAssertEqual(CurrencyFormatter.parse("+$1,200.00", currency: .usd), 1_200)
        XCTAssertEqual(CurrencyFormatter.parse("1,234.56", currency: .usd), TestSupport.dec("1234.56"))
        XCTAssertEqual(CurrencyFormatter.parse("100 USD", currency: .usd), 100)
        XCTAssertEqual(CurrencyFormatter.parse("USD 100.25", currency: .usd), TestSupport.dec("100.25"))
        XCTAssertEqual(CurrencyFormatter.parse("$0.00", currency: .usd), 0)
    }

    func testParseRejectsInvalidOrForeignInput() {
        XCTAssertNil(CurrencyFormatter.parse("", currency: .idr))
        XCTAssertNil(CurrencyFormatter.parse("   ", currency: .idr))
        XCTAssertNil(CurrencyFormatter.parse("abc", currency: .idr))
        XCTAssertNil(CurrencyFormatter.parse("Rp", currency: .idr))
        XCTAssertNil(CurrencyFormatter.parse("Rp12abc", currency: .idr))
        XCTAssertNil(CurrencyFormatter.parse("$500", currency: .idr))
        XCTAssertNil(CurrencyFormatter.parse("Rp500", currency: .usd))
        XCTAssertNil(CurrencyFormatter.parse("1.2.3", currency: .usd))
        XCTAssertNil(CurrencyFormatter.parse("--Rp500", currency: .idr))
    }

    func testParseFormatRoundTrip() {
        for amount in [0, 999, 1_000, 12_345, 48_290_500, 1_000_000_000] as [Decimal] {
            let text = CurrencyFormatter.format(amount, currency: .idr)
            XCTAssertEqual(CurrencyFormatter.parse(text, currency: .idr), amount, "IDR round trip for \(text)")
        }
        for amount in ["0", "0.01", "12.34", "1200", "48290.50", "1234567.89"] {
            let value = TestSupport.dec(amount)
            let text = CurrencyFormatter.format(value, currency: .usd)
            XCTAssertEqual(CurrencyFormatter.parse(text, currency: .usd), value, "USD round trip for \(text)")
        }
        let negativeText = CurrencyFormatter.format(-1_450_000, currency: .idr)
        XCTAssertEqual(CurrencyFormatter.parse(negativeText, currency: .idr), -1_450_000)
        let negativeUSD = CurrencyFormatter.format(TestSupport.dec("-500"), currency: .usd)
        XCTAssertEqual(CurrencyFormatter.parse(negativeUSD, currency: .usd), -500)
    }
}
