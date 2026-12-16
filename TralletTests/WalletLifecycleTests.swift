import CoreData
import XCTest
@testable import Trallet

final class WalletLifecycleTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!
    private let usd = CurrencyMetadata(code: "USD")!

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

    private func money(_ minor: Int64) -> Money {
        Money(minorUnits: minor, currency: usd)
    }

    private func makeWallet(name: String = "Trip") throws -> WalletSnapshot {
        try repository.createWallet(
            WalletDraft(name: name, currency: usd, openingBalance: money(50_000))
        )
    }

    private func makeTransaction(
        wallet: WalletSnapshot,
        kind: TransactionKind = .cashExpense,
        amount: Int64 = 2_500,
        category: String = "Food",
        operationID: UUID = UUID()
    ) throws -> TransactionSnapshot {
        try repository.createTransaction(
            TransactionDraft(
                operationID: operationID,
                walletID: wallet.id,
                kind: kind,
                amount: money(amount),
                category: category,
                date: SyntheticData.baseDate,
                paymentMethod: PaymentMethod.forKind(kind)
            )
        )
    }

    // MARK: - Metadata

    func testMetadataEditPersistsWithoutChangingIdentityOrCurrency() throws {
        let wallet = try makeWallet()
        try repository.updateWallet(
            id: wallet.id,
            metadata: WalletMetadataUpdate(name: "Renamed", thumbText: "RN", thumbBackgroundData: nil)
        )
        let updated = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(updated.id, wallet.id)
        XCTAssertEqual(updated.name, "Renamed")
        XCTAssertEqual(updated.currency.code, wallet.currency.code)
        XCTAssertEqual(updated.summary.cashAvailable, wallet.summary.cashAvailable)
    }

    func testDuplicateWalletNamesRemainIndependent() throws {
        let first = try makeWallet(name: "Twin Trip")
        let second = try makeWallet(name: "Twin Trip")
        XCTAssertNotEqual(first.id, second.id)

        try repository.deleteWallet(id: first.id, operationID: UUID())
        XCTAssertNil(try repository.wallet(id: first.id))
        XCTAssertNotNil(try repository.wallet(id: second.id))
    }

    // MARK: - Archive and restore

    func testArchivePreservesRecordsAndBlocksMutations() throws {
        let wallet = try makeWallet()
        let expense = try makeTransaction(wallet: wallet)
        let before = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(before.summary.cashAvailable, money(47_500))

        try repository.setArchived(id: wallet.id, at: Date())
        let archived = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertTrue(archived.isArchived)
        XCTAssertEqual(archived.summary, before.summary)
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id).count, 2)

        XCTAssertThrowsError(try makeTransaction(wallet: archived)) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
        let editDraft = TransactionDraft(
            walletID: archived.id,
            kind: .cashExpense,
            amount: money(1_000),
            category: "Food",
            date: SyntheticData.baseDate
        )
        XCTAssertThrowsError(try repository.updateTransaction(id: expense.id, draft: editDraft)) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
        XCTAssertThrowsError(try repository.deleteTransaction(id: expense.id, operationID: UUID())) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
        XCTAssertThrowsError(try repository.updateWallet(id: archived.id, metadata: WalletMetadataUpdate(name: "No", thumbText: "", thumbBackgroundData: nil))) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
        XCTAssertThrowsError(try repository.setBudget(id: archived.id, budget: money(1_000))) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
    }

    func testRestoreReenablesMutations() throws {
        let wallet = try makeWallet()
        try repository.setArchived(id: wallet.id, at: Date())
        try repository.setArchived(id: wallet.id, at: nil)

        let restored = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertFalse(restored.isArchived)
        let created = try makeTransaction(wallet: restored)
        XCTAssertEqual(created.walletID, restored.id)
    }

    // MARK: - Deletion

    func testConfirmedDeleteCascadesOnlySelectedWallet() throws {
        let first = try makeWallet(name: "First")
        let second = try makeWallet(name: "Second")
        _ = try makeTransaction(wallet: first)
        _ = try makeTransaction(wallet: second)

        try repository.deleteWallet(id: first.id, operationID: UUID())
        XCTAssertNil(try repository.wallet(id: first.id))
        XCTAssertEqual(try repository.ledger(forWallet: second.id).count, 2)
        let survivors = try repository.wallets()
        XCTAssertEqual(survivors.count, 1)
        XCTAssertEqual(survivors.first?.id, second.id)
    }

    // MARK: - Filtering does not alter summaries

    func testWalletSummaryIsIndependentOfActiveQuery() throws {
        let wallet = try makeWallet()
        _ = try makeTransaction(wallet: wallet, kind: .topUp, amount: 10_000, category: "Top up")
        _ = try makeTransaction(wallet: wallet, kind: .cashExpense, amount: 7_500)
        _ = try makeTransaction(wallet: wallet, kind: .cardExpense, amount: 5_000)

        let summary = try XCTUnwrap(try repository.wallet(id: wallet.id)).summary
        XCTAssertEqual(summary.cashAvailable, money(52_500))
        XCTAssertEqual(summary.totalTripSpend, money(12_500))

        let cardOnly = try repository.transactions(
            forWallet: wallet.id,
            matching: TransactionQuery(paymentMethods: [.card])
        )
        XCTAssertEqual(cardOnly.count, 1)
        XCTAssertEqual(cardOnly.first?.kind, .cardExpense)

        let after = try XCTUnwrap(try repository.wallet(id: wallet.id)).summary
        XCTAssertEqual(after, summary)
    }

    // MARK: - Duplicate submissions

    func testRepeatedOperationIDCreatesOneTransaction() throws {
        let wallet = try makeWallet()
        let operationID = UUID()
        let first = try makeTransaction(wallet: wallet, operationID: operationID)
        let second = try makeTransaction(wallet: wallet, operationID: operationID)
        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id).count, 2)
    }

    // MARK: - Relaunch persistence

    func testArchiveAndRestoreSurviveStoreReopen() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("TralletArchive-\(UUID().uuidString).sqlite")
        var containers: [NSPersistentContainer] = []
        defer {
            for container in containers {
                if let store = container.persistentStoreCoordinator.persistentStores.first {
                    try? container.persistentStoreCoordinator.remove(store)
                }
            }
            for suffix in ["", "-wal", "-shm"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }

        let firstContainer = TestStoreFactory.sqliteContainer(at: url)
        containers.append(firstContainer)
        let firstRepository = CoreDataLedgerRepository(context: firstContainer.viewContext)
        let wallet = try firstRepository.createWallet(
            WalletDraft(name: "Relaunch", currency: usd, openingBalance: money(50_000))
        )
        try firstRepository.setArchived(id: wallet.id, at: Date())

        let reopened = TestStoreFactory.sqliteContainer(at: url)
        containers.append(reopened)
        let reopenedRepository = CoreDataLedgerRepository(context: reopened.viewContext)
        let persisted = try XCTUnwrap(try reopenedRepository.wallet(id: wallet.id))
        XCTAssertTrue(persisted.isArchived)

        try reopenedRepository.setArchived(id: wallet.id, at: nil)
        let restored = try XCTUnwrap(try reopenedRepository.wallet(id: wallet.id))
        XCTAssertFalse(restored.isArchived)
        XCTAssertEqual(restored.summary.cashAvailable, money(50_000))
    }
}
