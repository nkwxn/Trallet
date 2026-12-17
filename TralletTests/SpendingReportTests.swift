import XCTest
@testable import Trallet

final class SpendingReportTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let eur = CurrencyMetadata(code: "EUR")!
    private let gbp = CurrencyMetadata(code: "GBP")!
    private let jpy = CurrencyMetadata(code: "JPY")!
    private let idr = CurrencyMetadata(code: "IDR")!
    private let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func money(_ major: String, _ currency: CurrencyMetadata? = nil) -> Money {
        try! Money(
            exactMajor: Decimal(string: major, locale: Locale(identifier: "en_US_POSIX"))!,
            currency: currency ?? usd
        )
    }

    private func wallet(
        currency: CurrencyMetadata? = nil,
        archived: Bool = false,
        defaultRate: ExchangeRateSnapshot? = nil,
        homeCurrency: CurrencyMetadata? = nil
    ) -> WalletSnapshot {
        let currency = currency ?? usd
        let summary = WalletFinancialSummary(
            cashAvailable: .zero(currency),
            cashExpenseTotal: .zero(currency),
            cardSpend: .zero(currency),
            totalTripSpend: .zero(currency),
            incomeTotal: .zero(currency),
            budgetRemaining: nil,
            overBudget: false,
            cardLimitRemaining: nil,
            cardLimitIsReferenceOnly: false
        )
        return WalletSnapshot(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Synthetic Trip",
            currency: currency,
            creationDate: referenceDate,
            updatedAt: referenceDate,
            archivedAt: archived ? referenceDate : nil,
            budget: nil,
            homeCurrency: homeCurrency,
            defaultRate: defaultRate,
            cardLimit: nil,
            cardLimitCurrency: nil,
            summary: summary
        )
    }

    private func entry(
        _ kind: TransactionKind,
        _ major: String,
        currency: CurrencyMetadata? = nil,
        category: String? = nil,
        date: Date? = Date(timeIntervalSince1970: 1_700_000_000),
        rateSnapshot: ExchangeRateSnapshot? = nil,
        id: UUID = UUID()
    ) -> LedgerEntry {
        let resolvedCategory: String
        if let category {
            resolvedCategory = category
        } else {
            switch kind {
            case .openingBalance: resolvedCategory = "Opening Balance"
            case .topUp: resolvedCategory = "Top up"
            case .cashExpense, .cardExpense: resolvedCategory = "Food"
            }
        }
        return LedgerEntry(
            id: id,
            kind: kind,
            amount: money(major, currency),
            category: resolvedCategory,
            date: date,
            createdAt: date,
            updatedAt: nil,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: nil,
            rateSnapshot: rateSnapshot,
            location: nil,
            attachmentIDs: [],
            hasAnomaly: false
        )
    }

    private func snapshot(
        home: CurrencyMetadata,
        rate: String,
        capturedAt: Date? = nil
    ) -> ExchangeRateSnapshot {
        try! ExchangeRateSnapshot(
            homeCurrency: home,
            rate: Decimal(string: rate, locale: Locale(identifier: "en_US_POSIX"))!,
            source: .manual,
            capturedAt: capturedAt
        )
    }

    // MARK: - Acceptance worked example

    func testWorkedExampleReconcilesAndReflectsEditAndDeletion() throws {
        var entries = [
            entry(.openingBalance, "500", id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!),
            entry(.topUp, "100", id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!),
            entry(.cashExpense, "75", category: "Food", id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!),
            entry(.cardExpense, "50", category: "Transport", id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!)
        ]
        let wallet = wallet()

        var report = try SpendingReportCalculator.report(wallet: wallet, entries: entries)
        XCTAssertEqual(report.totalExpenses, money("125"))
        XCTAssertEqual(report.cashExpenses, money("75"))
        XCTAssertEqual(report.cardExpenses, money("50"))
        XCTAssertEqual(report.cashPercentage?.percent, Decimal(60))
        XCTAssertEqual(report.cardPercentage?.percent, Decimal(40))
        XCTAssertEqual(report.expenseCount, 2)
        XCTAssertEqual(report.categories.map(\.category), ["Food", "Transport"])
        XCTAssertEqual(report.categories[0].total, money("75"))
        XCTAssertEqual(report.categories[0].percentage?.percent, Decimal(60))
        XCTAssertEqual(report.categories[1].total, money("50"))
        XCTAssertEqual(report.categories[1].percentage?.percent, Decimal(40))

        // Funding never enters category or payment-method spending.
        XCTAssertEqual(report.days.count, 1)
        XCTAssertEqual(report.days[0].total, money("125"))
        XCTAssertTrue(report.hasExpenses)

        entries[2] = entry(
            .cashExpense,
            "80",
            category: "Food",
            id: entries[2].id
        )
        report = try SpendingReportCalculator.report(wallet: wallet, entries: entries)
        XCTAssertEqual(report.totalExpenses, money("130"))
        XCTAssertEqual(report.cashExpenses, money("80"))
        XCTAssertEqual(report.cardExpenses, money("50"))
        XCTAssertEqual(report.categories.map(\.category), ["Food", "Transport"])
        XCTAssertEqual(report.categories[0].total, money("80"))
        XCTAssertEqual(
            report.categories[0].percentage?.percent,
            Decimal(string: "61.54", locale: Locale(identifier: "en_US_POSIX"))
        )

        entries.remove(at: 3)
        report = try SpendingReportCalculator.report(wallet: wallet, entries: entries)
        XCTAssertEqual(report.totalExpenses, money("80"))
        XCTAssertEqual(report.cashExpenses, money("80"))
        XCTAssertEqual(report.cardExpenses, money("0"))
        XCTAssertEqual(report.cashPercentage?.percent, Decimal(100))
        XCTAssertEqual(report.cardPercentage?.percent, Decimal(0))
        XCTAssertEqual(report.categories.map(\.category), ["Food"])
        XCTAssertEqual(report.categories[0].percentage?.percent, Decimal(100))
    }

    // MARK: - Aggregation and ordering

    func testFundingOnlyWalletProducesZeroReportAndNoMeaningfulSections() throws {
        let entries = [entry(.openingBalance, "500"), entry(.topUp, "100")]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)

        XCTAssertEqual(report.totalExpenses, money("0"))
        XCTAssertEqual(report.cashExpenses, money("0"))
        XCTAssertEqual(report.cardExpenses, money("0"))
        XCTAssertEqual(report.expenseCount, 0)
        XCTAssertTrue(report.categories.isEmpty)
        XCTAssertTrue(report.days.isEmpty)
        XCTAssertEqual(report.undatedExpenseTotal, money("0"))
        XCTAssertEqual(report.undatedExpenseCount, 0)
        XCTAssertNil(report.cashPercentage)
        XCTAssertNil(report.cardPercentage)
        XCTAssertEqual(report.homeEquivalent, .unavailable(.noExpenses))
        XCTAssertFalse(report.hasExpenses)
    }

    func testCategoriesPreserveCustomLabelsAndSortDeterministically() throws {
        let entries = [
            entry(.cashExpense, "50", category: "Zebra"),
            entry(.cashExpense, "50", category: "Food"),
            entry(.cashExpense, "50", category: "交通"),
            entry(.cashExpense, "50", category: ""),
            entry(.cashExpense, "20", category: "Lower amount")
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)

        XCTAssertEqual(report.categories.map(\.category), ["", "Food", "Zebra", "交通", "Lower amount"])
        XCTAssertEqual(report.categories.map(\.transactionCount), [1, 1, 1, 1, 1])
        XCTAssertEqual(report.categories.map(\.total.minorUnits), [5_000, 5_000, 5_000, 5_000, 2_000])
        XCTAssertEqual(report.totalExpenses.minorUnits, 22_000)
    }

    func testCalendarGroupingUsesInjectedCalendarAndExcludesUndatedFromDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!

        let lateFirstDay = calendar.date(from: DateComponents(year: 2024, month: 3, day: 9, hour: 23, minute: 30))!
        let earlySecondDay = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 0, minute: 30))!
        let sameSecondDay = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 18))!
        let entries = [
            entry(.cashExpense, "10", category: "Late", date: lateFirstDay),
            entry(.cashExpense, "20", category: "Early", date: earlySecondDay),
            entry(.cardExpense, "5", category: "Evening", date: sameSecondDay),
            entry(.cashExpense, "7", category: "Unknown", date: nil)
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries, calendar: calendar)

        XCTAssertEqual(report.days.count, 2)
        XCTAssertEqual(report.days[0].day, calendar.startOfDay(for: lateFirstDay))
        XCTAssertEqual(report.days[0].total, money("10"))
        XCTAssertEqual(report.days[1].day, calendar.startOfDay(for: earlySecondDay))
        XCTAssertEqual(report.days[1].total, money("25"))
        XCTAssertEqual(report.days[1].transactionCount, 2)
        XCTAssertEqual(report.undatedExpenseTotal, money("7"))
        XCTAssertEqual(report.undatedExpenseCount, 1)
        XCTAssertEqual(report.totalExpenses, money("42"))
        XCTAssertEqual(report.datedExpenseTotal, money("35"))
        XCTAssertEqual(report.categories.first(where: { $0.category == "Unknown" })?.total, money("7"))
    }

    func testAllUndatedExpensesRemainInTotalWithoutDailyRows() throws {
        let entries = [
            entry(.cashExpense, "11", date: nil),
            entry(.cardExpense, "4", date: nil)
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)

        XCTAssertEqual(report.totalExpenses, money("15"))
        XCTAssertTrue(report.days.isEmpty)
        XCTAssertEqual(report.undatedExpenseTotal, money("15"))
        XCTAssertEqual(report.undatedExpenseCount, 2)
        XCTAssertEqual(report.datedExpenseTotal, money("0"))
    }

    func testShuffledInputProducesIdenticalReport() throws {
        let entries = [
            entry(.openingBalance, "100", date: nil),
            entry(.cashExpense, "25", category: "Food", date: referenceDate),
            entry(.cardExpense, "10", category: "Transport", date: referenceDate.addingTimeInterval(86_400)),
            entry(.cashExpense, "5", category: "Food", date: nil)
        ]
        let wallet = wallet()
        let expected = try SpendingReportCalculator.report(wallet: wallet, entries: entries)
        let reversed = try SpendingReportCalculator.report(wallet: wallet, entries: entries.reversed())

        XCTAssertEqual(expected, reversed)
    }

    func testArchivedStateIsPreservedInReport() throws {
        let report = try SpendingReportCalculator.report(
            wallet: wallet(archived: true),
            entries: [entry(.cashExpense, "1")]
        )
        XCTAssertTrue(report.isArchived)
    }

    // MARK: - Home-currency coverage

    func testCompleteHomeCoverageUsesOnlyExpenseSnapshots() throws {
        let captured = referenceDate.addingTimeInterval(-3_600)
        let expenseRate = snapshot(home: eur, rate: "0.9", capturedAt: captured)
        let fundingRate = snapshot(home: gbp, rate: "0.8")
        let entries = [
            entry(.openingBalance, "500", rateSnapshot: fundingRate),
            entry(.topUp, "100", rateSnapshot: fundingRate),
            entry(.cashExpense, "10", rateSnapshot: expenseRate),
            entry(.cardExpense, "20", rateSnapshot: expenseRate)
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)

        XCTAssertEqual(
            report.homeEquivalent,
            .complete(homeCurrency: eur, total: money("27", eur), convertedCount: 2, totalCount: 2)
        )
    }

    func testPartialHomeCoverageProducesExplicitSubtotalOnly() throws {
        let expenseRate = snapshot(home: eur, rate: "0.9")
        let entries = [
            entry(.cashExpense, "10", rateSnapshot: expenseRate),
            entry(.cardExpense, "20")
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)

        XCTAssertEqual(
            report.homeEquivalent,
            .partial(homeCurrency: eur, subtotal: money("9", eur), convertedCount: 1, totalCount: 2)
        )
    }

    func testMissingSnapshotsIgnoreWalletDefaultRateAndReportUnavailable() throws {
        let defaultRate = snapshot(home: eur, rate: "0.9")
        let report = try SpendingReportCalculator.report(
            wallet: wallet(defaultRate: defaultRate, homeCurrency: eur),
            entries: [entry(.cashExpense, "10"), entry(.cardExpense, "20")]
        )
        XCTAssertEqual(report.homeEquivalent, .unavailable(.noStoredRates))
    }

    func testMixedHomeCurrenciesAreNeverCombined() throws {
        let entries = [
            entry(.cashExpense, "10", rateSnapshot: snapshot(home: gbp, rate: "0.8")),
            entry(.cardExpense, "10", rateSnapshot: snapshot(home: eur, rate: "0.9"))
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)
        XCTAssertEqual(report.homeEquivalent, .unavailable(.mixedHomeCurrencies(["EUR", "GBP"])))
    }

    func testInvalidStoredSameCurrencyRateInvalidatesHomeSectionOnly() throws {
        let invalid = snapshot(home: usd, rate: "2")
        let entries = [
            entry(.cashExpense, "10", rateSnapshot: invalid),
            entry(.cardExpense, "5")
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)
        XCTAssertEqual(report.totalExpenses, money("15"))
        XCTAssertEqual(report.homeEquivalent, .unavailable(.invalidStoredSnapshot))
    }

    func testConversionOverflowInvalidatesHomeSectionSafely() throws {
        let hugeRate = snapshot(home: jpy, rate: "100000000000000000000")
        let entries = [
            entry(.cashExpense, "100", rateSnapshot: hugeRate),
            entry(.cardExpense, "50")
        ]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)
        XCTAssertEqual(report.totalExpenses, money("150"))
        XCTAssertEqual(report.homeEquivalent, .unavailable(.conversionOverflow))
    }

    func testConvertedSubtotalOverflowInvalidatesHomeSectionSafely() throws {
        let idrSnapshot = snapshot(home: idr, rate: "10000")
        func largeExpense(_ kind: TransactionKind) -> LedgerEntry {
            LedgerEntry(
                id: UUID(),
                kind: kind,
                amount: Money(minorUnits: 600_000_000_000_000, currency: usd),
                category: "Food",
                date: referenceDate,
                createdAt: referenceDate,
                updatedAt: nil,
                paymentMethod: PaymentMethod.forKind(kind),
                notes: nil,
                rateSnapshot: idrSnapshot,
                location: nil,
                attachmentIDs: [],
                hasAnomaly: false
            )
        }
        let entries = [largeExpense(.cashExpense), largeExpense(.cardExpense)]
        let report = try SpendingReportCalculator.report(wallet: wallet(), entries: entries)
        XCTAssertEqual(report.homeEquivalent, .unavailable(.conversionOverflow))
    }

    // MARK: - Integrity

    func testForeignCurrencyEntryIsRejected() {
        let entries = [entry(.cashExpense, "10", currency: idr)]
        XCTAssertThrowsError(try SpendingReportCalculator.report(wallet: wallet(), entries: entries)) { error in
            XCTAssertEqual(
                error as? SpendingReportError,
                .ledger(.currencyMismatch(expected: "USD", actual: "IDR"))
            )
        }
    }

    func testCheckedOverflowIsRejected() {
        let large = Money(minorUnits: Int64.max - 2, currency: usd)
        let entries = [
            LedgerEntry(
                id: UUID(),
                kind: .cashExpense,
                amount: large,
                category: "Food",
                date: referenceDate,
                createdAt: referenceDate,
                updatedAt: nil,
                paymentMethod: .cash,
                notes: nil,
                rateSnapshot: nil,
                location: nil,
                attachmentIDs: [],
                hasAnomaly: false
            ),
            LedgerEntry(
                id: UUID(),
                kind: .cardExpense,
                amount: money("1"),
                category: "Food",
                date: referenceDate,
                createdAt: referenceDate,
                updatedAt: nil,
                paymentMethod: .card,
                notes: nil,
                rateSnapshot: nil,
                location: nil,
                attachmentIDs: [],
                hasAnomaly: false
            )
        ]
        XCTAssertThrowsError(try SpendingReportCalculator.report(wallet: wallet(), entries: entries)) { error in
            XCTAssertEqual(error as? SpendingReportError, .ledger(.overflow))
        }
    }

    func testPercentagesRoundOnceAndFormatDeterministically() throws {
        let percentage = try XCTUnwrap(ReportPercentage.make(partMinorUnits: 1, totalMinorUnits: 3))
        XCTAssertEqual(percentage.percent, Decimal(string: "33.33", locale: Locale(identifier: "en_US_POSIX")))
        XCTAssertEqual(percentage.fraction, 1.0 / 3.0, accuracy: 0.0001)
        let usLocale = Locale(identifier: "en_US")
        XCTAssertEqual(percentage.text(locale: usLocale), "33.33%")
        XCTAssertEqual(percentage.spokenText(locale: usLocale), "33%")
        XCTAssertNil(ReportPercentage.make(partMinorUnits: 0, totalMinorUnits: 0))
    }
}
