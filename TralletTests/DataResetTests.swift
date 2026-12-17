import CoreData
import XCTest
@testable import Trallet

@MainActor
final class DataResetTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!
    private var settings: SettingsService!
    private var journal: ResetJournal!
    private let usd = CurrencyMetadata(code: "USD")!

    override func setUp() {
        super.setUp()
        suiteName = "com.trallet.tests.reset.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        container = TestStoreFactory.inMemoryContainer()
        repository = CoreDataLedgerRepository(context: container.viewContext)
        settings = SettingsService(defaults: defaults)
        journal = ResetJournal(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        container = nil
        repository = nil
        settings = nil
        journal = nil
        super.tearDown()
    }

    // MARK: - Fixtures

    private func money(_ minor: Int64) -> Money {
        Money(minorUnits: minor, currency: usd)
    }

    private func makeService(
        store: @escaping () -> LedgerStoreResetting?,
        cleanup: @escaping () -> Int = { 0 }
    ) -> DataResetService {
        DataResetService(
            ledgerStoreProvider: store,
            settings: settings,
            journal: journal,
            fileCleanup: cleanup
        )
    }

    private func makeService(cleanup: @escaping () -> Int = { 0 }) -> DataResetService {
        let repo = repository!
        return makeService(store: { repo }, cleanup: cleanup)
    }

    @discardableResult
    private func seedSyntheticData() throws -> (active: WalletSnapshot, archived: WalletSnapshot) {
        let active = try repository.createWallet(WalletDraft(
            name: "Active Trip",
            currency: usd,
            openingBalance: money(50_000)
        ))
        try repository.setBudget(id: active.id, budget: money(40_000))
        _ = try repository.createTransaction(TransactionDraft(
            operationID: UUID(),
            walletID: active.id,
            kind: .cashExpense,
            amount: money(2_500),
            category: "Food",
            date: SyntheticData.baseDate,
            paymentMethod: .cash
        ))
        _ = try repository.createTransaction(TransactionDraft(
            operationID: UUID(),
            walletID: active.id,
            kind: .cardExpense,
            amount: money(1_000),
            category: "Transport",
            date: SyntheticData.baseDate,
            paymentMethod: .card,
            attachments: [AttachmentDraft(data: Data([0x89, 0x50, 0x4E, 0x47]), mimeType: "image/png", capturedAt: nil)],
            replacesAttachments: true
        ))
        let archived = try repository.createWallet(WalletDraft(
            name: "Archived Trip",
            currency: usd,
            openingBalance: money(10_000)
        ))
        try repository.setBudget(id: archived.id, budget: money(5_000))
        try repository.setArchived(id: archived.id, at: SyntheticData.baseDate)
        return (active, archived)
    }

    private func seedPreferences() {
        settings.setDisplayName("Nico")
        settings.setHomeCurrency(usd)
        settings.setAppearance(.dark)
    }

    private func counts() throws -> (wallets: Int, transactions: Int, attachments: Int) {
        (
            try container.viewContext.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: "Wallet")),
            try container.viewContext.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: "Transaction")),
            try container.viewContext.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: "Attachment"))
        )
    }

    // MARK: - Confirmed reset

    func testConfirmedResetRemovesAllFinancialDataAndPreferences() throws {
        try seedSyntheticData()
        seedPreferences()
        defaults.set("keep-me", forKey: "unrelated.setting")
        let exportURL = FileManager.default.temporaryDirectory.appendingPathComponent("trallet-export-\(UUID().uuidString).txt")
        try Data("exported copy".utf8).write(to: exportURL)
        defer { try? FileManager.default.removeItem(at: exportURL) }

        let outcome = try makeService().resetAllData()

        XCTAssertEqual(outcome, .completed)
        XCTAssertTrue(try repository.wallets().isEmpty)
        let after = try counts()
        XCTAssertEqual(after.wallets, 0)
        XCTAssertEqual(after.transactions, 0)
        XCTAssertEqual(after.attachments, 0)
        XCTAssertEqual(settings.profile, .default)
        for key in [ProfileSettings.Keys.displayName, ProfileSettings.Keys.homeCurrency, ProfileSettings.Keys.appearance] {
            XCTAssertNil(defaults.object(forKey: key))
        }
        XCTAssertEqual(defaults.string(forKey: "unrelated.setting"), "keep-me")
        XCTAssertFalse(journal.hasPendingCleanup)
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportURL.path))

        // A new wallet can be created immediately after the reset.
        let newWallet = try repository.createWallet(WalletDraft(
            name: "Fresh Trip",
            currency: usd,
            openingBalance: money(1_000)
        ))
        XCTAssertEqual(try repository.wallets().map(\.id), [newWallet.id])
    }

    func testConfirmedResetCleansExportStagingButPreservesSharedCopies() throws {
        try seedSyntheticData()
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("trallet-reset-exports-\(UUID().uuidString)", isDirectory: true)
        let staging = root.appendingPathComponent("TralletExports", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let sharedCopy = root.appendingPathComponent("previously-shared-export.csv")
        try Data("shared copy".utf8).write(to: sharedCopy)
        let unrelated = root.appendingPathComponent("unrelated.txt")
        try Data("unrelated".utf8).write(to: unrelated)

        let exportStore = ExportFileStore(directoryURL: staging)
        let staged = try exportStore.writeCSV(data: Data("staged".utf8), walletName: "Reset Trip")
        XCTAssertTrue(FileManager.default.fileExists(atPath: staged.path))

        let service = makeService(cleanup: { exportStore.cleanupAllAndCountLeftovers() })
        let outcome = try service.resetAllData()

        XCTAssertEqual(outcome, .completed)
        XCTAssertFalse(FileManager.default.fileExists(atPath: staged.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: sharedCopy.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))
        XCTAssertFalse(journal.hasPendingCleanup)
        XCTAssertEqual(exportStore.cleanupAllAndCountLeftovers(), 0)
    }

    func testExternalAttachmentBlobIsRemovedOnReset() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("trallet-reset-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("store.sqlite")

        let sqliteContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        let sqliteRepository = CoreDataLedgerRepository(context: sqliteContainer.viewContext)
        let wallet = try sqliteRepository.createWallet(WalletDraft(
            name: "Receipt Trip",
            currency: usd,
            openingBalance: money(50_000)
        ))
        let payload = Data((0..<2_000_000).map { UInt8(truncatingIfNeeded: $0) })
        _ = try sqliteRepository.createTransaction(TransactionDraft(
            operationID: UUID(),
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money(1_000),
            category: "Food",
            date: SyntheticData.baseDate,
            paymentMethod: .cash,
            attachments: [AttachmentDraft(data: payload, mimeType: "image/png", capturedAt: nil)],
            replacesAttachments: true
        ))
        XCTAssertEqual(try sqliteContainer.viewContext.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: "Attachment")), 1)

        let service = makeService(store: { sqliteRepository })
        let outcome = try service.resetAllData()

        XCTAssertEqual(outcome, .completed)
        XCTAssertEqual(try sqliteContainer.viewContext.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: "Attachment")), 0)

        // No attachment backing files survive in the store directory.
        let storeFiles: Set<String> = ["store.sqlite", "store.sqlite-wal", "store.sqlite-shm"]
        let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
        var remainingFiles: [String] = []
        while let url = enumerator?.nextObject() as? URL {
            let values = try url.resourceValues(forKeys: [.isRegularFileKey])
            if values.isRegularFile == true, !storeFiles.contains(url.lastPathComponent) {
                remainingFiles.append(url.path)
            }
        }
        XCTAssertTrue(remainingFiles.isEmpty, "Unexpected files after reset: \(remainingFiles)")
    }

    func testResetCleansPreMigrationBackupDirectory() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("trallet-backup-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("store.sqlite")
        let backupDirectory = PersistentStoreController.backupDirectory(forStoreAt: storeURL)
        try FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        try Data("legacy copy".utf8).write(to: backupDirectory.appendingPathComponent("pre-migration.sqlite"))

        XCTAssertEqual(AppOwnedFileCleanup.removeFinancialBackups(forStoreAt: nil), 0)
        XCTAssertEqual(AppOwnedFileCleanup.removeFinancialBackups(forStoreAt: storeURL), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: backupDirectory.path))
        // Calling again on a missing directory is safe.
        XCTAssertEqual(AppOwnedFileCleanup.removeFinancialBackups(forStoreAt: storeURL), 0)
    }

    func testResetPersistsAcrossStoreReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("trallet-reset-reopen-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("store.sqlite")

        let firstContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        let firstRepository = CoreDataLedgerRepository(context: firstContainer.viewContext)
        _ = try firstRepository.createWallet(WalletDraft(name: "Trip", currency: usd, openingBalance: money(10_000)))
        let service = makeService(store: { firstRepository })
        XCTAssertEqual(try service.resetAllData(), .completed)

        let reopenedContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        let reopenedRepository = CoreDataLedgerRepository(context: reopenedContainer.viewContext)
        XCTAssertTrue(try reopenedRepository.wallets().isEmpty)
        let created = try reopenedRepository.createWallet(WalletDraft(name: "After Reset", currency: usd, openingBalance: money(1_000)))
        XCTAssertEqual(try reopenedRepository.wallets().map(\.id), [created.id])
    }

    // MARK: - Failure, partial cleanup and retry

    private final class FailingSaveContext: NSManagedObjectContext, @unchecked Sendable {
        var isFailing = false

        override func save() throws {
            if isFailing {
                throw NSError(domain: "DataResetTests", code: 1, userInfo: nil)
            }
            try super.save()
        }
    }

    func testInjectedSaveFailurePreservesDataAndSettings() throws {
        try seedSyntheticData()
        seedPreferences()

        let failingContext = FailingSaveContext(concurrencyType: .mainQueueConcurrencyType)
        failingContext.persistentStoreCoordinator = container.persistentStoreCoordinator
        let failingRepository = CoreDataLedgerRepository(context: failingContext)
        let service = makeService(store: { failingRepository })

        failingContext.isFailing = true
        XCTAssertThrowsError(try service.resetAllData()) { error in
            XCTAssertEqual(error as? DataResetError, .ledgerDeletionFailed)
        }

        let afterFailure = try counts()
        XCTAssertEqual(afterFailure.wallets, 2)
        XCTAssertEqual(afterFailure.transactions, 4)
        XCTAssertEqual(afterFailure.attachments, 1)
        XCTAssertEqual(settings.profile.displayName, "Nico")
        XCTAssertEqual(settings.profile.homeCurrency?.code, "USD")
        XCTAssertEqual(settings.profile.appearance, .dark)
        XCTAssertFalse(journal.hasPendingCleanup)

        // A safe retry succeeds once persistence recovers.
        failingContext.isFailing = false
        XCTAssertEqual(try service.resetAllData(), .completed)
        let afterRetry = try counts()
        XCTAssertEqual(afterRetry.wallets, 0)
        XCTAssertEqual(afterRetry.transactions, 0)
        XCTAssertEqual(afterRetry.attachments, 0)
        XCTAssertEqual(settings.profile, .default)
    }

    func testPartialCleanupFailureReportsWarningAndRetryFinishes() throws {
        try seedSyntheticData()
        seedPreferences()
        var cleanupCalls = 0
        let service = makeService(cleanup: {
            cleanupCalls += 1
            return cleanupCalls == 1 ? 1 : 0
        })

        let first = try service.resetAllData()
        XCTAssertEqual(first, .completedWithWarnings(pendingCleanupCount: 1))
        XCTAssertTrue(try repository.wallets().isEmpty)
        XCTAssertEqual(settings.profile, .default)
        XCTAssertTrue(journal.hasPendingCleanup)

        let second = try service.resetAllData()
        XCTAssertEqual(second, .completed)
        XCTAssertFalse(journal.hasPendingCleanup)
        XCTAssertEqual(cleanupCalls, 2)
    }

    func testRepeatedResetIsSafe() throws {
        try seedSyntheticData()
        let service = makeService()
        XCTAssertEqual(try service.resetAllData(), .completed)
        XCTAssertEqual(try service.resetAllData(), .completed)
        XCTAssertEqual(try service.resetAllData(), .completed)
    }

    private final class CallbackLedgerStore: LedgerStoreResetting {
        let inner: LedgerStoreResetting
        let onDelete: () -> Void

        init(inner: LedgerStoreResetting, onDelete: @escaping () -> Void) {
            self.inner = inner
            self.onDelete = onDelete
        }

        func deleteAllLedgerData() throws {
            onDelete()
            try inner.deleteAllLedgerData()
        }
    }

    func testConcurrentReentryIsRejectedAndDoesNotInterruptOuterReset() throws {
        try seedSyntheticData()
        let repo = repository!
        var nestedResult: Result<DataResetOutcome, Error>?
        var service: DataResetService!
        let spy = CallbackLedgerStore(inner: repo) {
            nestedResult = Result { try service.resetAllData() }
        }
        service = makeService(store: { spy })

        let outcome = try service.resetAllData()

        XCTAssertEqual(outcome, .completed)
        guard case .failure(let error) = nestedResult else {
            return XCTFail("Expected nested reset to be rejected")
        }
        XCTAssertEqual(error as? DataResetError, .alreadyInProgress)
        XCTAssertTrue(try repository.wallets().isEmpty)
    }

    func testStorageUnavailableLeavesEverythingUntouched() throws {
        try seedSyntheticData()
        seedPreferences()
        let service = makeService(store: { nil })

        XCTAssertThrowsError(try service.resetAllData()) { error in
            XCTAssertEqual(error as? DataResetError, .storageUnavailable)
        }
        XCTAssertEqual(try repository.wallets().count, 2)
        XCTAssertEqual(settings.profile.displayName, "Nico")
        XCTAssertFalse(journal.hasPendingCleanup)
    }

    // MARK: - Interrupted reset

    func testResumePendingCleanupOnlyCleansFilesAndPreferences() throws {
        try seedSyntheticData()
        seedPreferences()
        journal.markCleanupPending()
        var cleanupCalls = 0
        let service = makeService(cleanup: {
            cleanupCalls += 1
            return 0
        })

        XCTAssertTrue(service.resumePendingCleanupIfNeeded())
        XCTAssertEqual(cleanupCalls, 1)
        XCTAssertEqual(settings.profile, .default)
        XCTAssertFalse(journal.hasPendingCleanup)
        // The ledger was not touched by the resume itself.
        XCTAssertEqual(try repository.wallets().count, 2)
    }

    func testResumeKeepsJournalWhenCleanupStillFails() throws {
        try seedSyntheticData()
        seedPreferences()
        journal.markCleanupPending()
        let service = makeService(cleanup: { 2 })

        XCTAssertFalse(service.resumePendingCleanupIfNeeded())
        XCTAssertTrue(journal.hasPendingCleanup)
        XCTAssertEqual(settings.profile, .default)
        XCTAssertEqual(try repository.wallets().count, 2)
    }

    func testResumeDoesNothingWithoutJournal() throws {
        try seedSyntheticData()
        seedPreferences()
        var cleanupCalls = 0
        let service = makeService(cleanup: {
            cleanupCalls += 1
            return 0
        })

        XCTAssertFalse(service.resumePendingCleanupIfNeeded())
        XCTAssertEqual(cleanupCalls, 0)
        XCTAssertEqual(settings.profile.displayName, "Nico")
        XCTAssertEqual(try repository.wallets().count, 2)
    }

    // MARK: - Profile view model coordination

    private final class CountingLedgerStore: LedgerStoreResetting {
        let inner: LedgerStoreResetting
        private(set) var calls = 0

        init(inner: LedgerStoreResetting) {
            self.inner = inner
        }

        func deleteAllLedgerData() throws {
            calls += 1
            try inner.deleteAllLedgerData()
        }
    }

    func testCancellingConfirmationNeverRunsReset() throws {
        try seedSyntheticData()
        seedPreferences()
        let repo = repository!
        let spy = CountingLedgerStore(inner: repo)
        let service = makeService(store: { spy })
        var completed = 0
        let model = ProfileViewModel(settings: settings, dataReset: service, onResetCompleted: { completed += 1 })

        // Presenting the confirmation is not a reset; cancelling leaves everything intact.
        model.isConfirmingReset = true
        model.isConfirmingReset = false

        XCTAssertEqual(spy.calls, 0)
        XCTAssertEqual(completed, 0)
        XCTAssertEqual(try repository.wallets().count, 2)
        XCTAssertEqual(settings.profile.displayName, "Nico")
        XCTAssertEqual(model.resetState, .idle)
    }

    func testConfirmedResetNotifiesCompletionAndRestoresDefaults() throws {
        try seedSyntheticData()
        seedPreferences()
        let repo = repository!
        var completed = 0
        let service = makeService(store: { repo })
        let model = ProfileViewModel(settings: settings, dataReset: service, onResetCompleted: { completed += 1 })

        model.confirmReset()

        XCTAssertEqual(completed, 1)
        XCTAssertEqual(model.resetState, .idle)
        XCTAssertEqual(model.profile, .default)
        XCTAssertEqual(model.nameDraft, "")
        XCTAssertTrue(try repository.wallets().isEmpty)
        XCTAssertFalse(journal.hasPendingCleanup)
    }

    func testFailedResetKeepsDataAndReportsFailure() throws {
        try seedSyntheticData()
        seedPreferences()
        let repo = repository!
        let service = makeService(store: { repo })
        var completed = 0
        let model = ProfileViewModel(settings: settings, dataReset: service, onResetCompleted: { completed += 1 })

        // Verify that a throwing store surfaces a recoverable failure state.
        let failing = ProfileViewModel(
            settings: settings,
            dataReset: makeService(store: { ThrowingLedgerStore() }),
            onResetCompleted: { completed += 1 }
        )
        failing.confirmReset()

        XCTAssertEqual(completed, 0)
        guard case .failed(let message) = failing.resetState else {
            return XCTFail("Expected failed state, got \(failing.resetState)")
        }
        XCTAssertFalse(message.isEmpty)
        XCTAssertEqual(try repository.wallets().count, 2)
        XCTAssertEqual(settings.profile.displayName, "Nico")
        failing.dismissResetOutcome()
        XCTAssertEqual(failing.resetState, .idle)

        // The working view model still resets cleanly afterwards.
        model.confirmReset()
        XCTAssertEqual(completed, 1)
        XCTAssertEqual(model.resetState, .idle)
        XCTAssertTrue(try repository.wallets().isEmpty)
    }

    func testPartialCleanupIsReportedToTheViewModel() throws {
        try seedSyntheticData()
        seedPreferences()
        let repo = repository!
        let service = makeService(store: { repo }, cleanup: { 3 })
        var completed = 0
        let model = ProfileViewModel(settings: settings, dataReset: service, onResetCompleted: { completed += 1 })

        model.confirmReset()

        XCTAssertEqual(completed, 0)
        XCTAssertEqual(model.resetState, .completedWithWarnings(pendingCleanupCount: 3))
        XCTAssertTrue(try repository.wallets().isEmpty)
        XCTAssertEqual(settings.profile, .default)
        model.dismissResetOutcome()
        XCTAssertEqual(model.resetState, .idle)
    }

    private final class ThrowingLedgerStore: LedgerStoreResetting {
        func deleteAllLedgerData() throws {
            throw RepositoryError.storage
        }
    }
}
