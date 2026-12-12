import XCTest
@testable import Trallet

final class CurrencyMetadataTests: XCTestCase {
    func testScalesMatchPolicy() {
        XCTAssertEqual(CurrencyMetadata(code: "USD")?.scale, 2)
        XCTAssertEqual(CurrencyMetadata(code: "SGD")?.scale, 2)
        XCTAssertEqual(CurrencyMetadata(code: "IDR")?.scale, 2)
        XCTAssertEqual(CurrencyMetadata(code: "JPY")?.scale, 0)
        XCTAssertEqual(CurrencyMetadata(code: "KWD")?.scale, 3)
        XCTAssertEqual(CurrencyMetadata(code: "BHD")?.scale, 3)
        XCTAssertEqual(CurrencyMetadata(code: "OMR")?.scale, 3)
    }

    func testUnsupportedAndMalformedCodesAreRejected() {
        XCTAssertNil(CurrencyMetadata(code: "XYZ"))
        XCTAssertNil(CurrencyMetadata(code: "US"))
        XCTAssertNil(CurrencyMetadata(code: "US$"))
        XCTAssertNil(CurrencyMetadata(code: "123"))
    }

    func testCodesAreNormalized() {
        XCTAssertEqual(CurrencyMetadata(code: "usd")?.code, "USD")
    }

    func testScaleMismatchRejected() {
        XCTAssertNil(CurrencyMetadata(code: "USD", scale: 3))
        XCTAssertNotNil(CurrencyMetadata(code: "USD", scale: 2))
    }

    func testEverySupportedCodeHasScaleAndName() {
        XCTAssertGreaterThan(CurrencyCatalog.supportedCodes.count, 100)
        for code in CurrencyCatalog.supportedCodes {
            XCTAssertNotNil(CurrencyCatalog.scale(for: code), code)
            XCTAssertFalse(CurrencyCatalog.displayNames[code]?.isEmpty ?? true, code)
        }
    }
}
