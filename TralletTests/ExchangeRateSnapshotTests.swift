import XCTest
@testable import Trallet

final class ExchangeRateSnapshotTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let idr = CurrencyMetadata(code: "IDR")!
    private let sgd = CurrencyMetadata(code: "SGD")!

    func testValidSnapshotConvertsAtItsOwnRate() throws {
        let snapshot = try ExchangeRateSnapshot(homeCurrency: idr, rate: 16_000, source: .manual, capturedAt: nil)
        let dollars = try Money(exactMajor: 100, currency: usd)
        let rupiah = try snapshot.homeAmount(for: dollars)
        XCTAssertEqual(rupiah.minorUnits, 160_000_000)
    }

    func testInvalidRatesRejected() {
        XCTAssertThrowsError(try ExchangeRateSnapshot(homeCurrency: idr, rate: 0, source: .manual, capturedAt: nil))
        XCTAssertThrowsError(try ExchangeRateSnapshot(homeCurrency: idr, rate: -5, source: .manual, capturedAt: nil))
        XCTAssertThrowsError(try ExchangeRateSnapshot(homeCurrency: idr, rate: Decimal.nan, source: .manual, capturedAt: nil))
    }

    func testSameCurrencyRequiresUnitRate() throws {
        let good = try ExchangeRateSnapshot(homeCurrency: usd, rate: 1, source: .manual, capturedAt: nil)
        XCTAssertNoThrow(try good.validate(forAccountingCurrency: usd))
        let bad = try ExchangeRateSnapshot(homeCurrency: usd, rate: 2, source: .manual, capturedAt: nil)
        XCTAssertThrowsError(try bad.validate(forAccountingCurrency: usd))
    }

    func testSnapshotIsValueSemanticAndStable() throws {
        let capturedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshot = try ExchangeRateSnapshot(homeCurrency: sgd, rate: Decimal(string: "1.35")!, source: .manual, capturedAt: capturedAt)
        var copy = snapshot
        copy = try ExchangeRateSnapshot(homeCurrency: sgd, rate: 2, source: .manual, capturedAt: capturedAt)
        XCTAssertEqual(snapshot.rate, Decimal(string: "1.35")!)
        XCTAssertNotEqual(copy, snapshot)

        let amount = try Money(exactMajor: Decimal(string: "10")!, currency: usd)
        let first = try snapshot.homeAmount(for: amount)
        let second = try snapshot.homeAmount(for: amount)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.minorUnits, 1_350)
    }
}
