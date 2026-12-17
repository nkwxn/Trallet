import CoreData
import XCTest
@testable import Trallet

/// Repeatable performance benchmarks for the PRD §7 targets. These use
/// isolated in-memory stores with synthetic data; physical-device verification
/// procedure is documented in Reports/PHASE5_REPORT.md.
@MainActor
final class PerformanceTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
    private let categories = ["Food & drinks", "Transport", "Accommodation", "Shopping", "Activities", "Other"]
    private let pngData = Data([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52
    ])

    private func makeWallet(
        repository: CoreDataLedgerRepository,
        name: String = "Benchmark Trip"
    ) throws -> WalletSnapshot {
        try repository.createWallet(WalletDraft(
            name: name,
            currency: usd,
            openingBalance: Money(minorUnits: 50_000_000, currency: usd),
            thumbText: "BT",
            createdAt: baseDate
        ))
    }

    private func populate(
        repository: CoreDataLedgerRepository,
        walletID: UUID,
        count: Int
    ) throws {
        for index in 0..<count {
            let kind: TransactionKind = index % 7 == 0 ? .cardExpense : .cashExpense
            let dayOffset = index % 45
            let date = baseDate.addingTimeInterval(Double(dayOffset) * 86_400 + Double(index % 86_400))
            var attachments: [AttachmentDraft] = []
            if index % 25 == 0 {
                attachments = [AttachmentDraft(data: pngData, mimeType: "image/png", capturedAt: date)]
            }
            _ = try repository.createTransaction(TransactionDraft(
                walletID: walletID,
                kind: kind,
                amount: Money(minorUnits: Int64(1_250 + (index % 900)), currency: usd),
                category: categories[index % categories.count],
                date: date,
                paymentMethod: PaymentMethod.forKind(kind),
                notes: index % 3 == 0 ? "Synthetic benchmark note \(index) — lunch near station" : nil,
                attachments: attachments,
                replacesAttachments: !attachments.isEmpty
            ))
        }
    }

    private func fixture(count: Int) throws -> (CoreDataLedgerRepository, CoreDataHelper, WalletSnapshot) {
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let wallet = try makeWallet(repository: repository)
        if count > 0 {
            try populate(repository: repository, walletID: wallet.id, count: count)
        }
        let helper = CoreDataHelper(context: container.viewContext)
        return (repository, helper, wallet)
    }

    private func measureOptions() -> XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        return options
    }

    // MARK: - Dataset boundaries

    func testEmptyHundredAndThousandTransactionDatasetsReconcile() throws {
        for count in [0, 100, 1_000] {
            let (repository, _, wallet) = try fixture(count: count)
            let ledger = try repository.ledger(forWallet: wallet.id)
            XCTAssertEqual(ledger.filter { !$0.kind.isFunding }.count, count)
            let snapshot = try XCTUnwrap(repository.wallet(id: wallet.id))
            let expectedExpenseMinor = ledger
                .filter { $0.kind.isExpense }
                .reduce(Int64(0)) { $0 + $1.amount.minorUnits }
            XCTAssertEqual(snapshot.summary.totalTripSpend.minorUnits, expectedExpenseMinor)
            XCTAssertEqual(snapshot.summary.cardSpend.minorUnits, ledger
                .filter { $0.kind == .cardExpense }
                .reduce(Int64(0)) { $0 + $1.amount.minorUnits })
        }
    }

    // MARK: - Normal transaction save

    func testNormalTransactionSaveWithinPRDTotalOnSimulator() throws {
        let (repository, _, wallet) = try fixture(count: 1_000)
        // Warm up Core Data before timing a single committed save.
        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: Money(minorUnits: 450, currency: usd),
            category: "Food & drinks",
            date: baseDate,
            paymentMethod: .cash
        ))
        let clock = ContinuousClock()
        var elapsedDurations: [Duration] = []
        for index in 0..<5 {
            let start = clock.now
            _ = try repository.createTransaction(TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: Money(minorUnits: Int64(500 + index), currency: usd),
                category: "Transport",
                date: baseDate.addingTimeInterval(Double(index) * 60),
                paymentMethod: .cash
            ))
            elapsedDurations.append(start.duration(to: clock.now))
        }
        let median = elapsedDurations.sorted { $0 < $1 }[elapsedDurations.count / 2]
        XCTAssertLessThan(
            median,
            .milliseconds(500),
            "Normal transaction save should complete within 500 ms excluding media/network"
        )
    }

    func testTransactionSavePerformanceMetric() throws {
        let (repository, _, wallet) = try fixture(count: 1_000)
        var nextIndex = 0
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()], options: measureOptions()) {
            nextIndex += 1
            _ = try? repository.createTransaction(TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: Money(minorUnits: Int64(700 + nextIndex), currency: usd),
                category: "Food & drinks",
                date: baseDate,
                paymentMethod: .cash
            ))
        }
    }

    // MARK: - History, filtering, reporting, export

    func testTransactionHistoryAndFilterPerformanceForThousandTransactions() throws {
        let (repository, helper, wallet) = try fixture(count: 1_000)
        let walletID = wallet.id
        let query = TransactionQuery(
            searchText: "benchmark",
            kinds: [.cashExpense, .cardExpense],
            categories: ["Food & drinks", "Transport"],
            paymentMethods: [.cash],
            startDate: baseDate,
            endDate: baseDate.addingTimeInterval(20 * 86_400)
        )
        measure(
            metrics: [XCTClockMetric(), XCTMemoryMetric()],
            options: measureOptions()
        ) {
            _ = try? repository.transactions(forWallet: walletID, matching: query)
            if let managedWallet = helper.walletsArray.first(where: { $0.id == walletID }) {
                _ = helper.readAllTransactions(for: managedWallet, query: query)
            }
        }
    }

    func testLedgerAggregationAndReportPerformanceForThousandTransactions() throws {
        let (repository, _, wallet) = try fixture(count: 1_000)
        let walletID = wallet.id
        measure(
            metrics: [XCTClockMetric(), XCTMemoryMetric()],
            options: measureOptions()
        ) {
            guard let snapshot = try? repository.wallet(id: walletID),
                  let entries = try? repository.ledger(forWallet: walletID),
                  let report = try? SpendingReportCalculator.report(wallet: snapshot, entries: entries) else {
                XCTFail("Benchmark aggregation failed")
                return
            }
            XCTAssertEqual(report.totalExpenses.minorUnits, snapshot.summary.totalTripSpend.minorUnits)
        }
    }

    func testCSVExportPerformanceForThousandTransactions() throws {
        let (repository, _, wallet) = try fixture(count: 1_000)
        let entries = try repository.ledger(forWallet: wallet.id)
        measure(
            metrics: [XCTClockMetric(), XCTMemoryMetric()],
            options: measureOptions()
        ) {
            _ = try? WalletCSVExporter.data(wallet: wallet, entries: entries)
        }
    }
}
