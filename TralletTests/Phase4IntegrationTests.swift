import CoreData
import XCTest
@testable import Trallet

@MainActor
final class Phase4IntegrationTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let eur = CurrencyMetadata(code: "EUR")!
    private let date = Date(timeIntervalSince1970: 1_700_000_000)
    private var temporaryRoot: URL!
    private var storeDirectory: URL!

    override func setUp() {
        super.setUp()
        temporaryRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("TralletPhase4Integration-\(UUID().uuidString)", isDirectory: true)
        storeDirectory = temporaryRoot.appendingPathComponent("TralletExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: temporaryRoot, withIntermediateDirectories: true)
    }

    override func tearDown() {
        if let temporaryRoot = temporaryRoot {
            try? FileManager.default.removeItem(at: temporaryRoot)
        }
        temporaryRoot = nil
        storeDirectory = nil
        super.tearDown()
    }

    private func money(_ major: String, _ currency: CurrencyMetadata? = nil) -> Money {
        try! Money(
            exactMajor: Decimal(string: major, locale: Locale(identifier: "en_US_POSIX"))!,
            currency: currency ?? usd
        )
    }

    private func report(repository: CoreDataLedgerRepository, walletID: UUID) throws -> SpendingReport {
        let wallet = try XCTUnwrap(repository.wallet(id: walletID))
        let entries = try repository.ledger(forWallet: walletID)
        return try SpendingReportCalculator.report(wallet: wallet, entries: entries)
    }

    private func makeExportService(repository: CoreDataLedgerRepository) -> ExportService {
        ExportService(
            walletProvider: { try repository.wallet(id: $0) },
            ledgerProvider: { try repository.ledger(forWallet: $0) },
            fileStore: ExportFileStore(directoryURL: storeDirectory)
        )
    }

    private func createWallet(
        repository: CoreDataLedgerRepository,
        name: String,
        opening: String = "500"
    ) throws -> WalletSnapshot {
        try repository.createWallet(WalletDraft(
            name: name,
            currency: usd,
            openingBalance: money(opening)
        ))
    }

    private func createTransaction(
        repository: CoreDataLedgerRepository,
        walletID: UUID,
        kind: TransactionKind,
        amount: String,
        category: String,
        notes: String? = nil,
        rateSnapshot: ExchangeRateSnapshot? = nil
    ) throws -> TransactionSnapshot {
        try repository.createTransaction(TransactionDraft(
            walletID: walletID,
            kind: kind,
            amount: money(amount),
            category: category,
            date: date,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: notes,
            rateSnapshot: rateSnapshot
        ))
    }

    private func parsedCSV(_ artifact: ExportArtifact) throws -> [[String]] {
        let data = try Data(contentsOf: artifact.fileURL)
        return TestCSVParser.parse(try XCTUnwrap(String(data: data, encoding: .utf8)))
    }

    // MARK: - Wallet scope and committed changes

    func testReportAndExportAreWalletScopedAndReflectCommittedChanges() async throws {
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let wallet = try createWallet(repository: repository, name: "Primary Trip")
        let other = try createWallet(repository: repository, name: "Other Trip")
        _ = try createTransaction(repository: repository, walletID: wallet.id, kind: .topUp, amount: "100", category: "Top up")
        let cash = try createTransaction(repository: repository, walletID: wallet.id, kind: .cashExpense, amount: "75", category: "Food")
        let card = try createTransaction(repository: repository, walletID: wallet.id, kind: .cardExpense, amount: "50", category: "Transport")
        _ = try createTransaction(repository: repository, walletID: other.id, kind: .cashExpense, amount: "999", category: "Other")

        var current = try report(repository: repository, walletID: wallet.id)
        XCTAssertEqual(current.totalExpenses, money("125"))
        XCTAssertEqual(current.cashExpenses, money("75"))
        XCTAssertEqual(current.cardExpenses, money("50"))

        let service = makeExportService(repository: repository)
        let firstArtifact = try await service.prepareExport(walletID: wallet.id)
        var rows = try parsedCSV(firstArtifact)
        XCTAssertEqual(rows.count, 5) // header + opening, top-up, cash, card
        XCTAssertTrue(rows.dropFirst().allSatisfy { $0[0] == wallet.id.uuidString })
        XCTAssertFalse(rows.joined().contains(other.id.uuidString))
        XCTAssertFalse(rows.joined().contains("Other Trip"))
        XCTAssertFalse(rows.joined().contains("999.00"))
        service.discard(firstArtifact)

        _ = try repository.updateTransaction(
            id: cash.id,
            draft: TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: money("80"),
                category: "Food",
                date: date,
                paymentMethod: .cash
            )
        )
        current = try report(repository: repository, walletID: wallet.id)
        XCTAssertEqual(current.totalExpenses, money("130"))

        try repository.deleteTransaction(id: card.id, operationID: UUID())
        current = try report(repository: repository, walletID: wallet.id)
        XCTAssertEqual(current.totalExpenses, money("80"))
        XCTAssertEqual(current.categories.map(\.category), ["Food"])

        let finalArtifact = try await service.prepareExport(walletID: wallet.id)
        rows = try parsedCSV(finalArtifact)
        XCTAssertEqual(rows.dropFirst().count, 3)
        XCTAssertEqual(
            Set(rows.dropFirst().map { $0[4] }),
            Set(["openingBalance", "topUp", "cashExpense"])
        )
        XCTAssertFalse(rows.dropFirst().contains { $0[4] == "cardExpense" })
        service.discard(finalArtifact)
    }

    // MARK: - Filters and budget independence

    func testActiveHistorySearchAndFiltersDoNotRestrictReportingOrExport() async throws {
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let wallet = try createWallet(repository: repository, name: "Filter Trip")
        _ = try createTransaction(repository: repository, walletID: wallet.id, kind: .cashExpense, amount: "25", category: "Food")
        _ = try createTransaction(repository: repository, walletID: wallet.id, kind: .cardExpense, amount: "15", category: "Transport")

        var query = TransactionQuery()
        query.searchText = "Food"
        query.kinds = [.cashExpense]
        let filtered = try repository.transactions(forWallet: wallet.id, matching: query)
        XCTAssertEqual(filtered.count, 1)

        let report = try report(repository: repository, walletID: wallet.id)
        XCTAssertEqual(report.totalExpenses, money("40"))
        XCTAssertEqual(report.categories.map(\.category), ["Food", "Transport"])

        let service = makeExportService(repository: repository)
        let artifact = try await service.prepareExport(walletID: wallet.id)
        let rows = try parsedCSV(artifact)
        XCTAssertEqual(
            Set(rows.dropFirst().map { $0[5] }),
            Set(["Opening Balance", "Food", "Transport"])
        )
        service.discard(artifact)
    }

    func testBudgetChangesDoNotAffectReportOrExport() async throws {
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let wallet = try createWallet(repository: repository, name: "Budget Trip")
        _ = try createTransaction(repository: repository, walletID: wallet.id, kind: .cardExpense, amount: "30", category: "Food")
        let before = try report(repository: repository, walletID: wallet.id)
        let service = makeExportService(repository: repository)
        let beforeArtifact = try await service.prepareExport(walletID: wallet.id)
        let beforeCSV = try String(contentsOf: beforeArtifact.fileURL, encoding: .utf8)

        try repository.setBudget(id: wallet.id, budget: money("10"))
        let after = try report(repository: repository, walletID: wallet.id)
        let afterArtifact = try await service.prepareExport(walletID: wallet.id)
        let afterCSV = try String(contentsOf: afterArtifact.fileURL, encoding: .utf8)

        XCTAssertEqual(before, after)
        XCTAssertEqual(beforeCSV, afterCSV)
        service.discard(beforeArtifact)
        service.discard(afterArtifact)
    }

    // MARK: - Archived wallets

    func testArchivedWalletReportAndExportRemainAvailableAndReadOnly() async throws {
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let wallet = try createWallet(repository: repository, name: "Archived Trip")
        _ = try createTransaction(repository: repository, walletID: wallet.id, kind: .cashExpense, amount: "18", category: "Food", notes: "Synthetic archived note")
        try repository.setArchived(id: wallet.id, at: date)

        let report = try report(repository: repository, walletID: wallet.id)
        XCTAssertTrue(report.isArchived)
        XCTAssertEqual(report.totalExpenses, money("18"))

        let service = makeExportService(repository: repository)
        let artifact = try await service.prepareExport(walletID: wallet.id)
        let rows = try parsedCSV(artifact)
        let expenseRow = try XCTUnwrap(rows.dropFirst().first(where: { $0[4] == "cashExpense" }))
        XCTAssertEqual(expenseRow[14], "Synthetic archived note")
        service.discard(artifact)

        XCTAssertThrowsError(try createTransaction(
            repository: repository,
            walletID: wallet.id,
            kind: .cashExpense,
            amount: "1",
            category: "Food"
        )) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
    }

    // MARK: - Relaunch persistence

    func testReportAndExportMatchAfterSQLiteStoreReopen() async throws {
        let storeURL = temporaryRoot.appendingPathComponent("Phase4.sqlite")
        let firstContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        var reopenedContainer: NSPersistentContainer?
        defer {
            for container in [firstContainer, reopenedContainer].compactMap({ $0 }) {
                if let store = container.persistentStoreCoordinator.persistentStores.first {
                    try? container.persistentStoreCoordinator.remove(store)
                }
            }
            for suffix in ["", "-wal", "-shm"] {
                try? FileManager.default.removeItem(atPath: storeURL.path + suffix)
            }
        }

        let firstRepository = CoreDataLedgerRepository(context: firstContainer.viewContext)
        let wallet = try createWallet(repository: firstRepository, name: "Relaunch Trip")
        let snapshot = try ExchangeRateSnapshot(
            homeCurrency: eur,
            rate: 0.9,
            source: .manual,
            capturedAt: date
        )
        _ = try createTransaction(
            repository: firstRepository,
            walletID: wallet.id,
            kind: .cashExpense,
            amount: "75",
            category: "Food",
            notes: "Persisted note",
            rateSnapshot: snapshot
        )
        let firstReport = try report(repository: firstRepository, walletID: wallet.id)
        let firstService = makeExportService(repository: firstRepository)
        let firstArtifact = try await firstService.prepareExport(walletID: wallet.id)
        let firstCSV = try String(contentsOf: firstArtifact.fileURL, encoding: .utf8)
        firstService.discard(firstArtifact)

        let secondContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        reopenedContainer = secondContainer
        let secondRepository = CoreDataLedgerRepository(context: secondContainer.viewContext)
        let secondReport = try report(repository: secondRepository, walletID: wallet.id)
        let secondService = makeExportService(repository: secondRepository)
        let secondArtifact = try await secondService.prepareExport(walletID: wallet.id)
        let secondCSV = try String(contentsOf: secondArtifact.fileURL, encoding: .utf8)
        secondService.discard(secondArtifact)

        XCTAssertEqual(firstReport, secondReport)
        XCTAssertEqual(secondReport.totalExpenses, money("75"))
        XCTAssertEqual(secondCSV, firstCSV)
        let rows = TestCSVParser.parse(secondCSV)
        let expenseRow = try XCTUnwrap(rows.dropFirst().first(where: { $0[4] == "cashExpense" }))
        XCTAssertEqual(expenseRow[10], "0.9")
        XCTAssertEqual(expenseRow[13], "67.50")
        XCTAssertEqual(expenseRow[14], "Persisted note")
    }
}
