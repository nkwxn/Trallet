import CoreData
import MapKit
import UIKit
import XCTest
@testable import Trallet

final class MigrationTests: XCTestCase {
    private var storeURL: URL!
    private var controllers: [PersistentStoreController] = []

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("TralletMigration-\(UUID().uuidString).sqlite")
    }

    override func tearDown() {
        for controller in controllers {
            unload(controller.container)
        }
        controllers = []
        removeStoreFiles()
        let backupDirectory = storeURL.deletingLastPathComponent().appendingPathComponent("TralletBackup", isDirectory: true)
        try? FileManager.default.removeItem(at: backupDirectory)
        storeURL = nil
        super.tearDown()
    }

    private func removeStoreFiles() {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storeURL.path + suffix)
        }
    }

    private func unload(_ container: NSPersistentContainer) {
        let coordinator = container.persistentStoreCoordinator
        for store in coordinator.persistentStores {
            try? coordinator.remove(store)
        }
    }

    @discardableResult
    private func boot() -> StorageState {
        let controller = PersistentStoreController(storeURLOverride: storeURL)
        controllers.append(controller)
        return controller.bootstrap()
    }

    private var latestContainer: NSPersistentContainer {
        controllers.last!.container
    }

    // MARK: - Upgrade

    func testLegacyStoreUpgradesPreservingRecords() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)

        let currentModel = TestStoreFactory.inMemoryContainer().managedObjectModel
        XCTAssertEqual(StoreMigrator.compatibility(ofStoreAt: storeURL, currentModel: currentModel), .legacy)

        XCTAssertEqual(boot(), .ready)
        let context = latestContainer.viewContext

        let wallets = try context.fetch(Wallet.fetchRequest())
        XCTAssertEqual(wallets.count, 4)
        let transactions = try context.fetch(Transaction.fetchRequest())
        XCTAssertEqual(transactions.count, 15)

        let walletIDs = wallets.compactMap { $0.id }
        XCTAssertEqual(walletIDs.count, 4)
        XCTAssertEqual(Set(walletIDs).count, 4)
        let transactionIDs = transactions.compactMap { $0.id }
        XCTAssertEqual(transactionIDs.count, 15)
        XCTAssertEqual(Set(transactionIDs).count, 15)

        let domestic = try XCTUnwrap(wallets.first { $0.walletName == "Domestic Trip" })
        XCTAssertEqual(domestic.walletBaseCurrency, "IDR")
        XCTAssertEqual(domestic.currencyScale, 2)

        let cashExpense = try XCTUnwrap(transactions.first { $0.transAmount == 25_000 && $0.transCategory == "Food" && $0.transPaymentMethod == "Cash" })
        XCTAssertEqual(cashExpense.amountMinor, 2_500_000)
        XCTAssertEqual(cashExpense.kind, TransactionKind.cashExpense.rawValue)
        XCTAssertEqual(cashExpense.paymentMethod, PaymentMethod.cash.rawValue)
        XCTAssertEqual(cashExpense.currencyCode, "IDR")
        XCTAssertEqual(cashExpense.currencyScale, 2)
        XCTAssertEqual(cashExpense.parentWallet?.walletName, "Domestic Trip")

        let cardExpense = try XCTUnwrap(transactions.first { $0.transPaymentMethod == "Credit Card" && $0.transAmount == 100_000 })
        XCTAssertEqual(cardExpense.kind, TransactionKind.cardExpense.rawValue)
        XCTAssertEqual(cardExpense.amountMinor, 10_000_000)

        let opening = try XCTUnwrap(transactions.first { $0.transCategory == "Opening Balance" && $0.parentWallet?.walletName == "Domestic Trip" })
        XCTAssertEqual(opening.kind, TransactionKind.openingBalance.rawValue)
        XCTAssertNil(opening.paymentMethod)

        let topUp = try XCTUnwrap(transactions.first { $0.transCategory == "Top up" })
        XCTAssertEqual(topUp.kind, TransactionKind.topUp.rawValue)
        XCTAssertEqual(topUp.amountMinor, 50_000_000)

        let missingMethod = try XCTUnwrap(transactions.first { $0.transAmount == 2_000 })
        XCTAssertEqual(missingMethod.kind, TransactionKind.cashExpense.rawValue)
        XCTAssertEqual(missingMethod.paymentMethod, PaymentMethod.cash.rawValue)

        let jpyExpense = try XCTUnwrap(transactions.first { $0.parentWallet?.walletBaseCurrency == "JPY" && $0.transCategory == "Food" })
        XCTAssertEqual(jpyExpense.amountMinor, 3_000)
        XCTAssertEqual(jpyExpense.currencyScale, 0)
        XCTAssertEqual(jpyExpense.transLocationKeyword, "Synthetic Place")
        XCTAssertNotNil(jpyExpense.transLocationItem)
    }

    func testLegacyCachedTotalsAreReconciledFromTheLedger() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)
        XCTAssertEqual(boot(), .ready)

        let wallets = try latestContainer.viewContext.fetch(Wallet.fetchRequest())
        let domestic = try XCTUnwrap(wallets.first { $0.walletName == "Domestic Trip" })
        XCTAssertEqual(domestic.walletBaseBalance, 2_449_000, accuracy: 0.0001)
        XCTAssertEqual(domestic.walletCashTotalIncome, 500_000, accuracy: 0.0001)
        XCTAssertEqual(domestic.walletCashTotalExpense, 51_000, accuracy: 0.0001)
        XCTAssertEqual(domestic.walletCreditCardExpense, 100_000, accuracy: 0.0001)
    }

    func testIdenticallyNamedWalletsRemainIsolated() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)
        XCTAssertEqual(boot(), .ready)

        let context = latestContainer.viewContext
        let twins = try context.fetch(Wallet.fetchRequest()).filter { $0.walletName == "Twin Trip" }
        XCTAssertEqual(twins.count, 2)
        XCTAssertNotEqual(twins[0].objectID, twins[1].objectID)

        for wallet in twins {
            let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
            request.predicate = NSPredicate(format: "parentWallet == %@", wallet)
            let transactions = try context.fetch(request)
            XCTAssertEqual(transactions.count, 2)
            XCTAssertTrue(transactions.allSatisfy { $0.parentWallet?.objectID == wallet.objectID })
        }
    }

    func testMissingDatesStayUnknownAndMalformedRowsArePreserved() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)
        XCTAssertEqual(boot(), .ready)

        let context = latestContainer.viewContext
        let undated = try context.fetch(Transaction.fetchRequest()).filter { $0.transDateTime == nil }
        XCTAssertEqual(undated.count, 1)
        XCTAssertNil(undated[0].createdAt)
        XCTAssertNil(undated[0].updatedAt)

        let malformed = try XCTUnwrap(try context.fetch(Transaction.fetchRequest()).first { $0.transAmount == 3_000 && $0.parentWallet?.walletBaseCurrency == "IDR" })
        XCTAssertNotNil(malformed.transAttachments)
        XCTAssertNil(malformed.transAttachments as? [UIImage])
        XCTAssertEqual(malformed.amountMinor, 300_000)
    }

    func testPreMigrationBackupIsConsistentAndReadable() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)
        XCTAssertEqual(boot(), .ready)

        let backupURL = storeURL.deletingLastPathComponent()
            .appendingPathComponent("TralletBackup", isDirectory: true)
            .appendingPathComponent("pre-migration.sqlite")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupURL.path))

        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: try LegacyStoreBuilder.legacyModel())
        defer {
            for store in coordinator.persistentStores { try? coordinator.remove(store) }
        }
        try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: backupURL, options: [NSReadOnlyPersistentStoreOption: true])
        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        XCTAssertEqual(try context.count(for: Wallet.fetchRequest()), 4)
        XCTAssertEqual(try context.count(for: Transaction.fetchRequest()), 15)
    }

    // MARK: - Idempotence

    func testBackfillIsIdempotentAcrossRelaunch() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)
        XCTAssertEqual(boot(), .ready)

        let firstIDs = Set(try latestContainer.viewContext.fetch(Wallet.fetchRequest()).compactMap { $0.id })
        XCTAssertEqual(firstIDs.count, 4)
        let firstTransactionIDs = Set(try latestContainer.viewContext.fetch(Transaction.fetchRequest()).compactMap { $0.id })
        XCTAssertEqual(firstTransactionIDs.count, 15)

        let markerURL = StoreMigrator.backfillMarkerURL(forStoreAt: storeURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: markerURL.path), "backfill marker must be written")

        unload(latestContainer)
        XCTAssertEqual(boot(), .ready)
        XCTAssertNil(controllers.last?.lastReport)

        let secondIDs = Set(try latestContainer.viewContext.fetch(Wallet.fetchRequest()).compactMap { $0.id })
        XCTAssertEqual(firstIDs, secondIDs)
        let secondTransactionIDs = Set(try latestContainer.viewContext.fetch(Transaction.fetchRequest()).compactMap { $0.id })
        XCTAssertEqual(firstTransactionIDs, secondTransactionIDs)
    }

    func testBackfillFillsOnlyMissingIdentifiers() throws {
        let container = TestStoreFactory.sqliteContainer(at: storeURL)
        let helper = CoreDataHelper(context: container.viewContext)
        let wallet = SyntheticData.wallet(helper: helper, name: "Partial Trip", currency: "USD", openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        let presetWalletID = UUID()
        let presetTransactionID = UUID()
        wallet.setValue(presetWalletID, forKey: "id")
        transaction.setValue(presetTransactionID, forKey: "id")
        try container.viewContext.save()

        let report = try StoreBackfiller.runIfNeeded(container: container)
        XCTAssertNotNil(report)
        XCTAssertEqual(wallet.id, presetWalletID)
        XCTAssertEqual(transaction.id, presetTransactionID)
        XCTAssertEqual(transaction.amountMinor, 2_500)
        XCTAssertEqual(transaction.kind, TransactionKind.cashExpense.rawValue)
        XCTAssertEqual(wallet.walletBaseBalance, 475, accuracy: 0.0001)
        XCTAssertNil(try StoreBackfiller.runIfNeeded(container: container))
        unload(container)
    }

    // MARK: - Failure handling

    func testUnreadableStoreIsPreservedAndReported() throws {
        let garbage = Data("not a database".utf8)
        try garbage.write(to: storeURL)

        let state = boot()
        guard case .unavailable = state else {
            return XCTFail("Expected unavailable state, got \(state)")
        }
        XCTAssertEqual(try Data(contentsOf: storeURL), garbage)
        let backupDirectory = storeURL.deletingLastPathComponent().appendingPathComponent("TralletBackup", isDirectory: true)
        XCTAssertFalse(FileManager.default.fileExists(atPath: backupDirectory.path))
    }

    func testFreshStoreBecomesReady() throws {
        XCTAssertEqual(boot(), .ready)
        XCTAssertEqual(try latestContainer.viewContext.count(for: Wallet.fetchRequest()), 0)
    }

    func testCompatibilityDetectionForCurrentStore() throws {
        try LegacyStoreBuilder.makeLegacyStore(at: storeURL)
        XCTAssertEqual(boot(), .ready)

        let model = latestContainer.managedObjectModel
        XCTAssertEqual(StoreMigrator.compatibility(ofStoreAt: storeURL, currentModel: model), .current)
    }
}
