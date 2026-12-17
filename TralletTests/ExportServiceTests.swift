import XCTest
@testable import Trallet

@MainActor
final class ExportServiceTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let eur = CurrencyMetadata(code: "EUR")!
    private let date = Date(timeIntervalSince1970: 1_700_000_000)
    private var temporaryRoot: URL!
    private var storeDirectory: URL!

    override func setUp() {
        super.setUp()
        temporaryRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("TralletExportTests-\(UUID().uuidString)", isDirectory: true)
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

    private func wallet(name: String = "Export Trip", archived: Bool = false) -> WalletSnapshot {
        let summary = WalletFinancialSummary(
            cashAvailable: .zero(usd),
            cashExpenseTotal: .zero(usd),
            cardSpend: .zero(usd),
            totalTripSpend: .zero(usd),
            incomeTotal: .zero(usd),
            budgetRemaining: nil,
            overBudget: false,
            cardLimitRemaining: nil,
            cardLimitIsReferenceOnly: false
        )
        return WalletSnapshot(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: name,
            currency: usd,
            creationDate: date,
            updatedAt: date,
            archivedAt: archived ? date : nil,
            budget: nil,
            homeCurrency: nil,
            defaultRate: nil,
            cardLimit: nil,
            cardLimitCurrency: nil,
            summary: summary
        )
    }

    private func entry(
        _ kind: TransactionKind,
        _ major: String,
        category: String = "Food",
        date: Date? = Date(timeIntervalSince1970: 1_700_000_000),
        rateSnapshot: ExchangeRateSnapshot? = nil,
        notes: String? = nil
    ) -> LedgerEntry {
        LedgerEntry(
            id: UUID(),
            kind: kind,
            amount: money(major),
            category: category,
            date: date,
            createdAt: date,
            updatedAt: nil,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: notes,
            rateSnapshot: rateSnapshot,
            location: nil,
            attachmentIDs: [],
            hasAnomaly: false
        )
    }

    private func makeStore(now: @escaping () -> Date = { Date() }) -> ExportFileStore {
        ExportFileStore(directoryURL: storeDirectory, now: now)
    }

    private func makeService(
        wallet: WalletSnapshot? = nil,
        entries: [LedgerEntry] = [],
        store: ExportFileStore? = nil,
        encoder: ((WalletSnapshot, [LedgerEntry]) throws -> Data)? = nil
    ) -> ExportService {
        let resolvedWallet = wallet ?? self.wallet()
        let resolvedEntries = entries
        return ExportService(
            walletProvider: { requestedID in
                resolvedWallet.id == requestedID ? resolvedWallet : nil
            },
            ledgerProvider: { _ in resolvedEntries },
            fileStore: store ?? makeStore(),
            encoder: encoder ?? { try WalletCSVExporter.data(wallet: $0, entries: $1) }
        )
    }

    private func filesInStagingDirectory() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: storeDirectory,
            includingPropertiesForKeys: nil,
            options: []
        )) ?? []
    }

    // MARK: - Export content and file location

    func testPrepareExportWritesCompleteWalletCSVInsideDedicatedDirectory() async throws {
        let wallet = wallet()
        let entries = [
            entry(.openingBalance, "500", category: "Opening Balance"),
            entry(.topUp, "100", category: "Top up"),
            entry(.cashExpense, "75", category: "Food"),
            entry(.cardExpense, "50", category: "Transport")
        ]
        let service = makeService(wallet: wallet, entries: entries)

        let artifact = try await service.prepareExport(walletID: wallet.id)

        XCTAssertEqual(artifact.walletID, wallet.id)
        XCTAssertEqual(artifact.transactionCount, 4)
        XCTAssertTrue(FileManager.default.fileExists(atPath: artifact.fileURL.path))
        XCTAssertEqual(artifact.fileURL.deletingLastPathComponent().standardizedFileURL, storeDirectory.standardizedFileURL)
        XCTAssertTrue(artifact.fileURL.lastPathComponent.hasPrefix("Trallet-Export-Trip-"))
        XCTAssertTrue(artifact.fileURL.pathExtension == "csv")

        let data = try Data(contentsOf: artifact.fileURL)
        let rows = TestCSVParser.parse(try XCTUnwrap(String(data: data, encoding: .utf8)))
        XCTAssertEqual(rows.count, 5)
        XCTAssertEqual(rows.first, WalletCSVExporter.columns)
        XCTAssertEqual(
            Set(rows.dropFirst().map { $0[4] }),
            Set(["openingBalance", "topUp", "cashExpense", "cardExpense"])
        )
    }

    func testArchivedWalletCanExport() async throws {
        let wallet = wallet(archived: true)
        let service = makeService(wallet: wallet, entries: [entry(.openingBalance, "10")])
        let artifact = try await service.prepareExport(walletID: wallet.id)
        XCTAssertTrue(FileManager.default.fileExists(atPath: artifact.fileURL.path))
    }

    func testExportedFileHasOwnerOnlyPermissions() async throws {
        let wallet = wallet()
        let service = makeService(wallet: wallet, entries: [entry(.openingBalance, "10")])
        let artifact = try await service.prepareExport(walletID: wallet.id)
        let attributes = try FileManager.default.attributesOfItem(atPath: artifact.fileURL.path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
    }

    func testWalletNameCannotEscapeStagingDirectory() async throws {
        let wallet = wallet(name: "../../evil name\nwith control")
        let service = makeService(wallet: wallet, entries: [entry(.openingBalance, "10")])
        let artifact = try await service.prepareExport(walletID: wallet.id)

        XCTAssertEqual(artifact.fileURL.deletingLastPathComponent().standardizedFileURL, storeDirectory.standardizedFileURL)
        XCTAssertFalse(artifact.fileURL.lastPathComponent.contains("/"))
        XCTAssertFalse(artifact.fileURL.lastPathComponent.contains("\n"))
        XCTAssertTrue(artifact.fileURL.path.hasPrefix(storeDirectory.path + "/"))
    }

    func testTwoExportsProduceUniqueFileNames() async throws {
        let wallet = wallet()
        let service = makeService(wallet: wallet, entries: [entry(.openingBalance, "10")])
        let first = try await service.prepareExport(walletID: wallet.id)
        let second = try await service.prepareExport(walletID: wallet.id)

        XCTAssertNotEqual(first.fileURL, second.fileURL)
        XCTAssertEqual(filesInStagingDirectory().count, 2)
    }

    // MARK: - Cleanup

    func testDiscardRemovesOnlyStagedFile() async throws {
        let shared = temporaryRoot.appendingPathComponent("previously-shared.csv")
        try Data("shared".utf8).write(to: shared)
        let wallet = wallet()
        let service = makeService(wallet: wallet, entries: [entry(.openingBalance, "10")])
        let artifact = try await service.prepareExport(walletID: wallet.id)

        service.discard(artifact)

        XCTAssertFalse(FileManager.default.fileExists(atPath: artifact.fileURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: shared.path))
    }

    func testCleanupAllRemovesOnlyStagingDirectoryContents() async throws {
        let shared = temporaryRoot.appendingPathComponent("previously-shared.csv")
        try Data("shared".utf8).write(to: shared)
        let unrelated = temporaryRoot.appendingPathComponent("unrelated.txt")
        try Data("keep".utf8).write(to: unrelated)
        let wallet = wallet()
        let service = makeService(wallet: wallet, entries: [entry(.openingBalance, "10")])
        _ = try await service.prepareExport(walletID: wallet.id)
        XCTAssertEqual(filesInStagingDirectory().count, 1)

        let removed = service.cleanupAllExports()

        XCTAssertEqual(removed, 1)
        XCTAssertTrue(filesInStagingDirectory().isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: shared.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))
    }

    func testStaleCleanupRespectsAgeAndRecoversInterruptedSessionFiles() throws {
        let clock = Date(timeIntervalSince1970: 1_800_000_000)
        var current = clock.addingTimeInterval(7_200)
        let store = makeStore(now: { current })
        let oldFile = try store.writeCSV(data: Data("old".utf8), walletName: "Old Trip")
        try FileManager.default.setAttributes([.modificationDate: clock], ofItemAtPath: oldFile.path)

        let freshFile = try store.writeCSV(data: Data("fresh".utf8), walletName: "Fresh Trip")
        try FileManager.default.setAttributes(
            [.modificationDate: current.addingTimeInterval(-60)],
            ofItemAtPath: freshFile.path
        )

        let removed = store.cleanupStale(olderThan: 3_600)

        XCTAssertEqual(removed, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: oldFile.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: freshFile.path))

        current = current.addingTimeInterval(86_400)
        XCTAssertEqual(store.cleanupAll(), 1)
        XCTAssertTrue(filesInStagingDirectory().isEmpty)
    }

    // MARK: - Failure and duplicate protection

    func testMissingWalletFailsWithoutCreatingFile() async {
        let service = makeService()
        do {
            _ = try await service.prepareExport(walletID: UUID())
            XCTFail("Expected walletUnavailable")
        } catch {
            XCTAssertEqual(error as? ExportError, .walletUnavailable)
        }
        XCTAssertTrue(filesInStagingDirectory().isEmpty)
    }

    func testRepositoryFailureIsMappedWithoutCreatingFile() async {
        let wallet = wallet()
        let service = ExportService(
            walletProvider: { _ in wallet },
            ledgerProvider: { _ in throw RepositoryError.storage },
            fileStore: makeStore()
        )
        do {
            _ = try await service.prepareExport(walletID: wallet.id)
            XCTFail("Expected repositoryFailure")
        } catch {
            XCTAssertEqual(error as? ExportError, .repositoryFailure)
        }
        XCTAssertTrue(filesInStagingDirectory().isEmpty)
    }

    func testInvalidStoredRateFailsWithoutCreatingFile() async throws {
        let wallet = wallet()
        let invalid = try ExchangeRateSnapshot(
            homeCurrency: usd,
            rate: 2,
            source: .manual,
            capturedAt: date
        )
        let service = makeService(
            wallet: wallet,
            entries: [entry(.cashExpense, "10", rateSnapshot: invalid)]
        )
        do {
            _ = try await service.prepareExport(walletID: wallet.id)
            XCTFail("Expected invalidStoredRate")
        } catch {
            XCTAssertEqual(error as? ExportError, .invalidStoredRate)
        }
        XCTAssertTrue(filesInStagingDirectory().isEmpty)
    }

    func testConversionOverflowFailsWithoutCreatingFile() async throws {
        let wallet = wallet()
        let huge = try ExchangeRateSnapshot(
            homeCurrency: CurrencyMetadata(code: "JPY")!,
            rate: Decimal(string: "100000000000000000000", locale: Locale(identifier: "en_US_POSIX"))!,
            source: .manual,
            capturedAt: date
        )
        let service = makeService(
            wallet: wallet,
            entries: [entry(.cashExpense, "100", rateSnapshot: huge)]
        )
        do {
            _ = try await service.prepareExport(walletID: wallet.id)
            XCTFail("Expected conversionOverflow")
        } catch {
            XCTAssertEqual(error as? ExportError, .conversionOverflow)
        }
        XCTAssertTrue(filesInStagingDirectory().isEmpty)
    }

    func testDuplicateExportRequestIsRejectedWhileFirstIsActive() async throws {
        let wallet = wallet()
        let started = expectation(description: "encoding started")
        let release = DispatchSemaphore(value: 0)
        let service = makeService(
            wallet: wallet,
            entries: [entry(.openingBalance, "10")],
            encoder: { wallet, entries in
                started.fulfill()
                _ = release.wait(timeout: .now() + 5)
                return try WalletCSVExporter.data(wallet: wallet, entries: entries)
            }
        )

        let first = Task { try await service.prepareExport(walletID: wallet.id) }
        await fulfillment(of: [started], timeout: 3)

        do {
            _ = try await service.prepareExport(walletID: wallet.id)
            XCTFail("Expected duplicate export rejection")
        } catch {
            XCTAssertEqual(error as? ExportError, .alreadyInProgress)
        }

        release.signal()
        let artifact = try await first.value
        XCTAssertEqual(artifact.transactionCount, 1)
    }
}
