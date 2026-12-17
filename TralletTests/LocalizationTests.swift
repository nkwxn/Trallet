import XCTest
@testable import Trallet

final class LocalizationTests: XCTestCase {
    private let bundle = Bundle(for: AppDelegate.self)

    private func money(_ minorUnits: Int64, _ code: String) throws -> Money {
        Money(minorUnits: minorUnits, currency: try XCTUnwrap(CurrencyMetadata(code: code)))
    }

    func testEnglishStringCatalogIsBundledWithBaselineEntries() throws {
        let url = try XCTUnwrap(bundle.url(forResource: "Localizable", withExtension: "strings"))
        let compiled = try XCTUnwrap(NSDictionary(contentsOf: url))
        XCTAssertEqual(compiled["Profile"] as? String, "Profile")
        XCTAssertEqual(compiled["Privacy"] as? String, "Privacy")
        XCTAssertEqual(compiled["Reset all Trallet data?"] as? String, "Reset all Trallet data?")
        XCTAssertEqual(compiled["Unable to save transaction"] as? String, "Unable to save transaction")
    }

    func testMoneyFormattingIsLocaleAwareAcrossRequiredLocales() throws {
        let usd = try money(123_456, "USD")
        let kwd = try money(1_234_567, "KWD")
        let jpy = try money(123_456, "JPY")

        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_US")).string(from: usd),
            "USD 1,234.56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_SG")).string(from: usd),
            "USD 1,234.56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "id_ID")).string(from: usd),
            "USD 1.234,56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "ja_JP")).string(from: usd),
            "USD 1,234.56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_US")).string(from: kwd),
            "KWD 1,234.567"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "id_ID")).string(from: kwd),
            "KWD 1.234,567"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "ja_JP")).string(from: jpy),
            "JPY 123,456"
        )
    }

    func testParsingUsesLocaleSeparatorsWithoutChangingAccountingScale() throws {
        let usd = try XCTUnwrap(CurrencyMetadata(code: "USD"))
        let idr = try XCTUnwrap(CurrencyMetadata(code: "IDR"))
        let jpy = try XCTUnwrap(CurrencyMetadata(code: "JPY"))
        let kwd = try XCTUnwrap(CurrencyMetadata(code: "KWD"))

        XCTAssertEqual(
            try Money.parse("1.234,56", currency: usd, locale: Locale(identifier: "id_ID")).minorUnits,
            123_456
        )
        XCTAssertEqual(
            try Money.parse("1.234,56", currency: idr, locale: Locale(identifier: "id_ID")).minorUnits,
            123_456
        )
        XCTAssertEqual(
            try Money.parse("1,234", currency: jpy, locale: Locale(identifier: "ja_JP")).minorUnits,
            1_234
        )
        XCTAssertEqual(
            try Money.parse("1,234.567", currency: kwd, locale: Locale(identifier: "en_US")).minorUnits,
            1_234_567
        )
        XCTAssertThrowsError(
            try Money.parse("1,234.56", currency: jpy, locale: Locale(identifier: "en_US"))
        )
        XCTAssertThrowsError(
            try Money.parse("1.234,5678", currency: kwd, locale: Locale(identifier: "id_ID"))
        )
    }

    func testAccessibilityStringKeepsCurrencyCodeAndLocaleDigits() throws {
        let usd = try money(123_456, "USD")
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_US")).accessibilityString(from: usd),
            "1,234.56 USD"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "id_ID")).accessibilityString(from: usd),
            "1.234,56 USD"
        )
    }

    func testCurrencyMetadataNamesAreAvailableForSelectionLocales() throws {
        for code in ["USD", "SGD", "IDR", "JPY", "KWD"] {
            let metadata = try XCTUnwrap(CurrencyMetadata(code: code))
            XCTAssertFalse(metadata.displayName.isEmpty)
        }
    }
}
