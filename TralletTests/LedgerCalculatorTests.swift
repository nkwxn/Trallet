import XCTest
@testable import Trallet

final class LedgerCalculatorTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let idr = CurrencyMetadata(code: "IDR")!
    private let jpy = CurrencyMetadata(code: "JPY")!

    private func money(_ major: String, _ currency: CurrencyMetadata) -> Money {
        try! Money(exactMajor: Decimal(string: major, locale: Locale(identifier: "en_US_POSIX"))!, currency: currency)
    }

    private func entry(
        _ kind: TransactionKind,
        _ major: String,
        currency: CurrencyMetadata? = nil,
        date: Date? = Date(timeIntervalSince1970: 1_700_000_000),
        id: UUID = UUID()
    ) -> LedgerEntry {
        LedgerEntry(
            id: id,
            kind: kind,
            amount: money(major, currency ?? usd),
            category: kind == .topUp ? "Top up" : (kind == .openingBalance ? "Opening Balance" : "Food"),
            date: date,
            createdAt: date,
            updatedAt: nil,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: nil,
            rateSnapshot: nil,
            location: nil,
            attachmentIDs: [],
            hasAnomaly: false
        )
    }

    private func configuration(
        budget: String? = nil,
        cardLimit: String? = nil,
        cardLimitCurrency: CurrencyMetadata? = nil
    ) -> LedgerCalculator.WalletConfiguration {
        LedgerCalculator.WalletConfiguration(
            currency: usd,
            budget: budget.map { money($0, usd) },
            cardLimit: cardLimit.map { money($0, cardLimitCurrency ?? usd) },
            cardLimitCurrency: cardLimit != nil ? (cardLimitCurrency ?? usd) : nil
        )
    }

    // MARK: - ARCHITECTURE worked example

    func testWorkedExample() throws {
        var entries = [
            entry(.openingBalance, "500"),
            entry(.topUp, "100"),
            entry(.cashExpense, "75"),
            entry(.cardExpense, "50")
        ]

        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration(budget: "400"))
        XCTAssertEqual(summary.cashAvailable.minorUnits, 52_500)
        XCTAssertEqual(summary.cashExpenseTotal.minorUnits, 7_500)
        XCTAssertEqual(summary.cardSpend.minorUnits, 5_000)
        XCTAssertEqual(summary.totalTripSpend.minorUnits, 12_500)
        XCTAssertEqual(summary.incomeTotal.minorUnits, 10_000)
        XCTAssertEqual(summary.budgetRemaining?.minorUnits, 27_500)
        XCTAssertFalse(summary.overBudget)

        // Edit the cash expense from 75 to 80.
        entries[2] = entry(.cashExpense, "80", id: entries[2].id)
        let edited = try LedgerCalculator.summary(entries: entries, configuration: configuration(budget: "400"))
        XCTAssertEqual(edited.cashAvailable.minorUnits, 52_000)
        XCTAssertEqual(edited.totalTripSpend.minorUnits, 13_000)
        XCTAssertEqual(edited.budgetRemaining?.minorUnits, 27_000)

        // Delete the credit card expense.
        entries.remove(at: 3)
        let deleted = try LedgerCalculator.summary(entries: entries, configuration: configuration(budget: "400"))
        XCTAssertEqual(deleted.cashAvailable.minorUnits, 52_000)
        XCTAssertEqual(deleted.totalTripSpend.minorUnits, 8_000)
        XCTAssertEqual(deleted.budgetRemaining?.minorUnits, 32_000)
    }

    // MARK: - Classification rules

    func testFundingNeverEntersExpenseOrIncomeMetrics() throws {
        let entries = [entry(.openingBalance, "500"), entry(.topUp, "100")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration())
        XCTAssertEqual(summary.cashAvailable.minorUnits, 60_000)
        XCTAssertEqual(summary.totalTripSpend.minorUnits, 0)
        XCTAssertEqual(summary.cashExpenseTotal.minorUnits, 0)
        XCTAssertEqual(summary.incomeTotal.minorUnits, 10_000) // opening excluded
    }

    func testCardExpensesDoNotReduceCash() throws {
        let entries = [entry(.openingBalance, "100"), entry(.cardExpense, "40")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration())
        XCTAssertEqual(summary.cashAvailable.minorUnits, 10_000)
        XCTAssertEqual(summary.cardSpend.minorUnits, 4_000)
        XCTAssertEqual(summary.totalTripSpend.minorUnits, 4_000)
    }

    func testNegativeCashIsAValidRecordedState() throws {
        let entries = [entry(.openingBalance, "50"), entry(.cashExpense, "80")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration())
        XCTAssertEqual(summary.cashAvailable.minorUnits, -3_000)
        XCTAssertTrue(summary.cashAvailable.isNegative)
    }

    func testBudgetOverrunIsRecordedNotRejected() throws {
        let entries = [entry(.openingBalance, "500"), entry(.cardExpense, "120")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration(budget: "100"))
        XCTAssertEqual(summary.budgetRemaining?.minorUnits, -2_000)
        XCTAssertTrue(summary.overBudget)
    }

    func testMissingBudgetAndLimitAreNil() throws {
        let summary = try LedgerCalculator.summary(entries: [entry(.openingBalance, "10")], configuration: configuration())
        XCTAssertNil(summary.budgetRemaining)
        XCTAssertNil(summary.cardLimitRemaining)
        XCTAssertFalse(summary.cardLimitIsReferenceOnly)
        XCTAssertFalse(summary.overBudget)
    }

    func testCardLimitInSameCurrencyProducesRemaining() throws {
        let entries = [entry(.openingBalance, "100"), entry(.cardExpense, "30")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration(cardLimit: "200"))
        XCTAssertEqual(summary.cardLimitRemaining?.minorUnits, 17_000)
        XCTAssertFalse(summary.cardLimitIsReferenceOnly)
    }

    func testCardLimitInOtherCurrencyIsReferenceOnly() throws {
        let entries = [entry(.cardExpense, "30")]
        let summary = try LedgerCalculator.summary(
            entries: entries,
            configuration: configuration(cardLimit: "2000000", cardLimitCurrency: idr)
        )
        XCTAssertNil(summary.cardLimitRemaining)
        XCTAssertTrue(summary.cardLimitIsReferenceOnly)
    }

    func testCardLimitIsNotCashFunding() throws {
        let entries = [entry(.openingBalance, "100")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration(cardLimit: "500"))
        XCTAssertEqual(summary.cashAvailable.minorUnits, 10_000)
        XCTAssertEqual(summary.totalTripSpend.minorUnits, 0)
    }

    // MARK: - Integrity

    func testCurrencyMismatchRejected() {
        let entries = [entry(.openingBalance, "500"), entry(.cashExpense, "100000", currency: jpy)]
        XCTAssertThrowsError(try LedgerCalculator.summary(entries: entries, configuration: configuration())) { error in
            XCTAssertEqual(error as? LedgerError, .currencyMismatch(expected: "USD", actual: "JPY"))
        }
    }

    func testOverflowRejected() {
        let huge = Money(minorUnits: Int64.max, currency: usd)
        let entries = [
            LedgerEntry(id: UUID(), kind: .openingBalance, amount: huge, category: "Opening Balance", date: nil, createdAt: nil, updatedAt: nil, paymentMethod: nil, notes: nil, rateSnapshot: nil, location: nil, attachmentIDs: [], hasAnomaly: false),
            LedgerEntry(id: UUID(), kind: .topUp, amount: Money(minorUnits: 1, currency: usd), category: "Top up", date: nil, createdAt: nil, updatedAt: nil, paymentMethod: nil, notes: nil, rateSnapshot: nil, location: nil, attachmentIDs: [], hasAnomaly: false)
        ]
        XCTAssertThrowsError(try LedgerCalculator.summary(entries: entries, configuration: configuration())) { error in
            XCTAssertEqual(error as? LedgerError, .overflow)
        }
    }

    func testRepeatedCalculationIsStable() throws {
        let entries = [entry(.openingBalance, "500"), entry(.topUp, "100"), entry(.cashExpense, "75"), entry(.cardExpense, "50")]
        let first = try LedgerCalculator.summary(entries: entries, configuration: configuration(budget: "400"))
        for _ in 0..<50 {
            XCTAssertEqual(try LedgerCalculator.summary(entries: entries, configuration: configuration(budget: "400")), first)
        }
    }

    func testZeroOpeningBalanceAllowed() throws {
        let entries = [entry(.openingBalance, "0"), entry(.topUp, "20")]
        let summary = try LedgerCalculator.summary(entries: entries, configuration: configuration())
        XCTAssertEqual(summary.cashAvailable.minorUnits, 2_000)
    }
}
