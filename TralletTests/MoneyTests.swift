import XCTest
@testable import Trallet

final class MoneyTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let sgd = CurrencyMetadata(code: "SGD")!
    private let idr = CurrencyMetadata(code: "IDR")!
    private let jpy = CurrencyMetadata(code: "JPY")!
    private let kwd = CurrencyMetadata(code: "KWD")!
    private let enUS = Locale(identifier: "en_US")
    private let idID = Locale(identifier: "id_ID")

    private func major(_ text: String, _ currency: CurrencyMetadata) throws -> Money {
        try Money(exactMajor: Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!, currency: currency)
    }

    // MARK: - Stored minor units

    func testDocumentedScaleTable() throws {
        XCTAssertEqual(try major("25.75", usd).minorUnits, 2_575)
        XCTAssertEqual(try major("100.50", sgd).minorUnits, 10_050)
        XCTAssertEqual(try major("250000.00", idr).minorUnits, 25_000_000)
        XCTAssertEqual(try major("1500", jpy).minorUnits, 1_500)
        XCTAssertEqual(try major("12.345", kwd).minorUnits, 12_345)
    }

    func testZeroAmount() {
        XCTAssertEqual(Money.zero(usd).minorUnits, 0)
        XCTAssertTrue(Money.zero(usd).isZero)
    }

    func testExactMajorRejectsExcessPrecision() {
        XCTAssertThrowsError(try Money(exactMajor: Decimal(string: "1.234")!, currency: usd)) { error in
            XCTAssertEqual(error as? MoneyError, .fractionalDigitsExceeded(maximum: 2))
        }
        XCTAssertThrowsError(try Money(exactMajor: Decimal(string: "1500.5")!, currency: jpy)) { error in
            XCTAssertEqual(error as? MoneyError, .fractionalDigitsExceeded(maximum: 0))
        }
    }

    // MARK: - Parsing

    func testParsesRepeatedSeparatorsByLocale() throws {
        XCTAssertEqual(try Money.parse("25.75", currency: usd, locale: enUS).minorUnits, 2_575)
        XCTAssertEqual(try Money.parse("1,234.56", currency: usd, locale: enUS).minorUnits, 123_456)
        XCTAssertEqual(try Money.parse("1.234,56", currency: idr, locale: idID).minorUnits, 123_456)
        XCTAssertEqual(try Money.parse("1500,50", currency: usd, locale: idID).minorUnits, 150_050)
        XCTAssertEqual(try Money.parse("1500.50", currency: usd, locale: idID).minorUnits, 150_050)
        XCTAssertEqual(try Money.parse("250.000", currency: idr, locale: idID).minorUnits, 25_000_000)
        XCTAssertEqual(try Money.parse("1500", currency: jpy, locale: enUS).minorUnits, 1_500)
    }

    func testParsesSignedValuesAndEnforcesContext() throws {
        XCTAssertEqual(try Money.parse("-10.00", currency: usd, locale: enUS).minorUnits, -1_000)
        XCTAssertThrowsError(try Money.parse("-10.00", currency: usd, locale: enUS, allowsNegative: false)) { error in
            XCTAssertEqual(error as? MoneyError, .negativeAmountNotAllowed)
        }
    }

    func testRejectsInvalidInput() {
        for text in ["", "   ", "abc", "1.2.3", "12a", "$5"] {
            XCTAssertThrowsError(try Money.parse(text, currency: usd, locale: enUS), text)
        }
        XCTAssertThrowsError(try Money.parse("1.234", currency: usd, locale: enUS)) { error in
            XCTAssertEqual(error as? MoneyError, .fractionalDigitsExceeded(maximum: 2))
        }
    }

    func testParseFormattingRoundTrip() throws {
        let formatter = MoneyFormatter(locale: enUS)
        let money = try Money.parse("1,234.56", currency: usd, locale: enUS)
        XCTAssertEqual(formatter.string(from: money), "USD 1,234.56")
        let reparsed = try Money.parse("1,234.56", currency: usd, locale: enUS)
        XCTAssertEqual(reparsed, money)
    }

    // MARK: - Routing policy

    func testCalculatedValuesUseBankersRoundingOnce() throws {
        // Third digit 5 with an even preceding digit rounds down.
        XCTAssertEqual(try Money(calculated: Decimal(string: "2.345")!, currency: usd).minorUnits, 234)
        XCTAssertEqual(try Money(calculated: Decimal(string: "2.355")!, currency: usd).minorUnits, 236)
        XCTAssertEqual(try Money(calculated: Decimal(string: "2.3451")!, currency: usd).minorUnits, 235)
    }

    func testConversionUsesTargetScaleRounding() throws {
        let hundredUsd = try major("100", usd)
        let rupiah = try hundredUsd.converted(homePerUnit: 16_000, to: idr)
        XCTAssertEqual(rupiah.minorUnits, 160_000_000)

        let kwdAmount = try major("12.345", kwd)
        let usdAmount = try kwdAmount.converted(homePerUnit: Decimal(string: "3.25")!, to: usd)
        XCTAssertEqual(usdAmount.minorUnits, 4_012) // 40.12125 -> 40.12
    }

    func testConversionRateValidation() throws {
        let amount = try major("10", usd)
        XCTAssertThrowsError(try amount.converted(homePerUnit: 0, to: idr))
        XCTAssertThrowsError(try amount.converted(homePerUnit: -2, to: idr))
        XCTAssertThrowsError(try amount.converted(homePerUnit: 2, to: usd)) { error in
            XCTAssertEqual(error as? MoneyError, .invalidRate)
        }
        XCTAssertEqual(try amount.converted(homePerUnit: 1, to: usd), amount)
    }

    // MARK: - Arithmetic and overflow

    func testCheckedArithmetic() throws {
        let ten = try major("10", usd)
        let five = try major("5", usd)
        XCTAssertEqual(try ten.adding(five).minorUnits, 1_500)
        XCTAssertEqual(try ten.subtracting(five).minorUnits, 500)
        XCTAssertEqual(try five.subtracting(ten).minorUnits, -500)
    }

    func testCurrencyMismatchRejected() throws {
        let dollars = try major("10", usd)
        let yen = try major("10", jpy)
        XCTAssertThrowsError(try dollars.adding(yen)) { error in
            XCTAssertEqual(error as? MoneyError, .currencyMismatch(expected: "USD", actual: "JPY"))
        }
    }

    func testOverflowAndUnderflowDetected() {
        let maximum = Money(minorUnits: Int64.max, currency: usd)
        let minimum = Money(minorUnits: Int64.min, currency: usd)
        XCTAssertThrowsError(try maximum.adding(Money(minorUnits: 1, currency: usd))) { error in
            XCTAssertEqual(error as? MoneyError, .overflow)
        }
        XCTAssertThrowsError(try minimum.subtracting(Money(minorUnits: 1, currency: usd))) { error in
            XCTAssertEqual(error as? MoneyError, .overflow)
        }
        XCTAssertThrowsError(try Money(exactMajor: Decimal(string: "999999999999999999999")!, currency: usd))
    }

    // MARK: - Formatting

    func testFormattingUsesCurrencyScale() throws {
        let formatter = MoneyFormatter(locale: enUS)
        XCTAssertEqual(formatter.string(from: try major("25.75", usd)), "USD 25.75")
        XCTAssertEqual(formatter.string(from: try major("1500", jpy)), "JPY 1,500")
        XCTAssertEqual(formatter.string(from: try major("12.345", kwd)), "KWD 12.345")
        XCTAssertEqual(formatter.string(from: try major("25.75", usd), includesCurrencyCode: false), "25.75")

        let indonesian = MoneyFormatter(locale: idID)
        XCTAssertEqual(indonesian.string(from: try major("1234.56", idr)), "IDR 1.234,56")
    }

    // MARK: - Legacy bridge

    func testLegacyConversionPolicy() {
        let plain = Money.legacy(25.1, currency: usd)
        XCTAssertEqual(plain.money.minorUnits, 2_510)
        XCTAssertFalse(plain.precisionLoss)

        let noisy = Money.legacy(0.1 + 0.2, currency: usd)
        XCTAssertEqual(noisy.money.minorUnits, 30)
        XCTAssertTrue(noisy.precisionLoss)

        let rupiah = Money.legacy(2_000_000, currency: idr)
        XCTAssertEqual(rupiah.money.minorUnits, 200_000_000)
        XCTAssertFalse(rupiah.precisionLoss)
    }
}
