import CoreData
import XCTest
@testable import Trallet

final class TransactionEntryValidationTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!

    private let locale = Locale(identifier: "en_US")
    private let usd = CurrencyMetadata(code: "USD")!
    private let sgd = CurrencyMetadata(code: "SGD")!
    private let idr = CurrencyMetadata(code: "IDR")!
    private let jpy = CurrencyMetadata(code: "JPY")!
    private let kwd = CurrencyMetadata(code: "KWD")!

    override func setUp() {
        super.setUp()
        container = TestStoreFactory.inMemoryContainer()
        repository = CoreDataLedgerRepository(context: container.viewContext)
    }

    override func tearDown() {
        container = nil
        repository = nil
        super.tearDown()
    }

    // MARK: - Amount input

    func testCurrencyScalePrecisionIsEnforced() {
        XCTAssertEqual(try Money.parse("1,234.56", currency: usd, locale: locale).minorUnits, 123_456)
        XCTAssertEqual(try Money.parse("1,234.5", currency: sgd, locale: locale).minorUnits, 123_450)
        XCTAssertEqual(try Money.parse("1.234.567,89", currency: idr, locale: Locale(identifier: "id_ID")).minorUnits, 123_456_789)
        XCTAssertEqual(try Money.parse("1,234", currency: jpy, locale: locale).minorUnits, 1_234)
        XCTAssertEqual(try Money.parse("1.234", currency: kwd, locale: locale).minorUnits, 1_234)
    }

    func testExcessFractionalPrecisionIsRejectedNotRounded() {
        XCTAssertThrowsError(try Money.parse("10.005", currency: usd, locale: locale)) { error in
            XCTAssertEqual(error as? MoneyError, .fractionalDigitsExceeded(maximum: 2))
        }
        XCTAssertThrowsError(try Money.parse("100.5", currency: jpy, locale: locale))
        XCTAssertThrowsError(try Money.parse("1.2345", currency: kwd, locale: locale))
    }

    func testInvalidAndOverflowInputIsRejected() {
        XCTAssertThrowsError(try Money.parse("", currency: usd, locale: locale))
        XCTAssertThrowsError(try Money.parse("abc", currency: usd, locale: locale))
        XCTAssertThrowsError(try Money.parse("9223372036854775808", currency: usd, locale: locale))
        XCTAssertThrowsError(try Money.parse("-5", currency: usd, locale: locale, allowsNegative: false))
    }

    // MARK: - Repository draft validation

    private func wallet() throws -> WalletSnapshot {
        try repository.createWallet(
            WalletDraft(name: "Validation", currency: usd, openingBalance: Money(minorUnits: 50_000, currency: usd))
        )
    }

    func testNonPositiveExpenseAndTopUpAreRejected() throws {
        let wallet = try wallet()
        for amount in [Money(minorUnits: 0, currency: usd), Money(minorUnits: -100, currency: usd)] {
            XCTAssertThrowsError(try repository.createTransaction(
                TransactionDraft(walletID: wallet.id, kind: .cashExpense, amount: amount, category: "Food", date: SyntheticData.baseDate)
            )) { error in
                XCTAssertEqual(error as? RepositoryError, .validation(.nonPositiveAmount))
            }
        }
    }

    func testTopUpWithCardMethodIsRejected() throws {
        let wallet = try wallet()
        XCTAssertThrowsError(try repository.createTransaction(
            TransactionDraft(
                walletID: wallet.id,
                kind: .topUp,
                amount: Money(minorUnits: 1_000, currency: usd),
                category: "Top up",
                date: SyntheticData.baseDate,
                paymentMethod: .card
            )
        )) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.invalidPaymentMethod))
        }
    }

    func testMixedCurrencyAmountIsRejected() throws {
        let wallet = try wallet()
        let sgdCurrency = CurrencyMetadata(code: "SGD")!
        XCTAssertThrowsError(try repository.createTransaction(
            TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: Money(minorUnits: 1_000, currency: sgdCurrency),
                category: "Food",
                date: SyntheticData.baseDate
            )
        )) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.amountCurrencyMismatch))
        }
    }
}
