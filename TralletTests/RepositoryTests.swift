import CoreData
import XCTest
@testable import Trallet

final class RepositoryTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!
    private let usd = CurrencyMetadata(code: "USD")!
    private let jpy = CurrencyMetadata(code: "JPY")!
    private let idr = CurrencyMetadata(code: "IDR")!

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

    private func money(_ major: String, _ currency: CurrencyMetadata) -> Money {
        try! Money(exactMajor: Decimal(string: major, locale: Locale(identifier: "en_US_POSIX"))!, currency: currency)
    }

    private func makeWallet(
        name: String = "Trip",
        currency: CurrencyMetadata? = nil,
        opening: String = "500",
        operationID: UUID = UUID()
    ) throws -> WalletSnapshot {
        let currency = currency ?? usd
        let draft = WalletDraft(
            operationID: operationID,
            name: name,
            currency: currency,
            openingBalance: money(opening, currency)
        )
        return try repository.createWallet(draft)
    }

    private func makeTransaction(
        wallet: WalletSnapshot,
        kind: TransactionKind = .cashExpense,
        amount: String = "25",
        category: String = "Food",
        operationID: UUID = UUID()
    ) throws -> TransactionSnapshot {
        let draft = TransactionDraft(
            operationID: operationID,
            walletID: wallet.id,
            kind: kind,
            amount: money(amount, wallet.currency),
            category: category,
            date: SyntheticData.baseDate,
            paymentMethod: PaymentMethod.forKind(kind)
        )
        return try repository.createTransaction(draft)
    }

    private func currentWallet(_ id: UUID) throws -> WalletSnapshot {
        try XCTUnwrap(try repository.wallet(id: id))
    }

    // MARK: - Creation and protection

    func testCreateWalletCreatesProtectedOpeningEntry() throws {
        let wallet = try makeWallet(opening: "500")
        XCTAssertEqual(wallet.summary.cashAvailable.minorUnits, 50_000)

        let entries = try repository.ledger(forWallet: wallet.id)
        XCTAssertEqual(entries.count, 1)
        let opening = try XCTUnwrap(entries.first)
        XCTAssertEqual(opening.kind, .openingBalance)
        XCTAssertEqual(opening.amount.minorUnits, 50_000)

        let draft = TransactionDraft(walletID: wallet.id, kind: .cashExpense, amount: money("10", usd), category: "Food", date: SyntheticData.baseDate)
        XCTAssertThrowsError(try repository.updateTransaction(id: opening.id, draft: draft)) { error in
            XCTAssertEqual(error as? RepositoryError, .protectedEntry)
        }
        XCTAssertThrowsError(try repository.deleteTransaction(id: opening.id, operationID: UUID())) { error in
            XCTAssertEqual(error as? RepositoryError, .protectedEntry)
        }
        XCTAssertEqual(try currentWallet(wallet.id).summary.cashAvailable.minorUnits, 50_000)
    }

    func testCreateWalletRejectsInvalidInput() {
        XCTAssertThrowsError(try repository.createWallet(WalletDraft(name: "  ", currency: usd, openingBalance: money("0", usd)))) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.emptyName))
        }
        XCTAssertThrowsError(try repository.createWallet(WalletDraft(name: "Trip", currency: usd, openingBalance: Money(minorUnits: -100, currency: usd)))) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.negativeOpeningBalance))
        }
    }

    func testCreateTransactionValidatesAmountsAndCurrency() throws {
        let wallet = try makeWallet()
        XCTAssertThrowsError(try makeTransaction(wallet: wallet, amount: "0")) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.nonPositiveAmount))
        }
        let mismatched = TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money("10", jpy),
            category: "Food",
            date: SyntheticData.baseDate
        )
        XCTAssertThrowsError(try repository.createTransaction(mismatched)) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.amountCurrencyMismatch))
        }
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id).count, 1)
    }

    func testAttachmentLimitsApplyToNewAttachments() throws {
        let wallet = try makeWallet()
        let drafts = (0...5).map { _ in AttachmentDraft(data: Data([0x01]), mimeType: "image/png", capturedAt: nil) }
        let draft = TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money("10", usd),
            category: "Food",
            date: SyntheticData.baseDate,
            attachments: Array(drafts)
        )
        XCTAssertThrowsError(try repository.createTransaction(draft)) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.attachmentLimitExceeded))
        }
    }

    // MARK: - Duplicate submission protection

    func testRepeatedCreateWithSameOperationCreatesOneRecord() throws {
        let wallet = try makeWallet()
        let operationID = UUID()
        let first = try makeTransaction(wallet: wallet, amount: "25", operationID: operationID)
        let second = try makeTransaction(wallet: wallet, amount: "25", operationID: operationID)

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id).count, 2) // opening + one expense
        XCTAssertEqual(try currentWallet(wallet.id).summary.cashExpenseTotal.minorUnits, 2_500)
    }

    func testRepeatedDeleteWithSameOperationIsIdempotent() throws {
        let wallet = try makeWallet()
        let transaction = try makeTransaction(wallet: wallet, amount: "25")
        let operationID = UUID()

        try repository.deleteTransaction(id: transaction.id, operationID: operationID)
        XCTAssertNoThrow(try repository.deleteTransaction(id: transaction.id, operationID: operationID))
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id).count, 1)
    }

    // MARK: - Reconciliation

    func testUpdateRecalculatesSummaryAndLegacyTotals() throws {
        let wallet = try makeWallet()
        let transaction = try makeTransaction(wallet: wallet, amount: "25")

        let updated = try repository.updateTransaction(
            id: transaction.id,
            draft: TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: money("40", usd),
                category: "Food",
                date: SyntheticData.baseDate
            )
        )
        XCTAssertEqual(updated.amount.minorUnits, 4_000)

        let refreshed = try currentWallet(wallet.id)
        XCTAssertEqual(refreshed.summary.cashAvailable.minorUnits, 46_000)
        XCTAssertEqual(refreshed.summary.cashExpenseTotal.minorUnits, 4_000)
        XCTAssertEqual(refreshed.summary.totalTripSpend.minorUnits, 4_000)

        let managed = try XCTUnwrap(try fetchWalletManaged(id: wallet.id))
        XCTAssertEqual(managed.walletBaseBalance, 460, accuracy: 0.0001)
        XCTAssertEqual(managed.walletCashTotalExpense, 40, accuracy: 0.0001)
    }

    func testChangingKindMovesAmountBetweenBuckets() throws {
        let wallet = try makeWallet()
        let transaction = try makeTransaction(wallet: wallet, amount: "30", category: "Hotel")

        _ = try repository.updateTransaction(
            id: transaction.id,
            draft: TransactionDraft(
                walletID: wallet.id,
                kind: .cardExpense,
                amount: money("30", usd),
                category: "Hotel",
                date: SyntheticData.baseDate
            )
        )
        let refreshed = try currentWallet(wallet.id)
        XCTAssertEqual(refreshed.summary.cashExpenseTotal.minorUnits, 0)
        XCTAssertEqual(refreshed.summary.cardSpend.minorUnits, 3_000)
        XCTAssertEqual(refreshed.summary.cashAvailable.minorUnits, 50_000)
    }

    func testBudgetAndReferenceCardLimit() throws {
        let idrWallet = try makeWallet(name: "Bali", currency: idr, opening: "2000000")
        try repository.setBudget(id: idrWallet.id, budget: money("1000000", idr))
        let wallet = try currentWallet(idrWallet.id)
        XCTAssertEqual(wallet.budget?.minorUnits, 100_000_000)
        XCTAssertEqual(wallet.summary.budgetRemaining?.minorUnits, 100_000_000)

        let usdLimit = WalletDraft(name: "USD", currency: usd, openingBalance: money("0", usd), cardLimit: money("300", idr), cardLimitCurrency: idr)
        let limited = try repository.createWallet(usdLimit)
        XCTAssertTrue(limited.summary.cardLimitIsReferenceOnly)
        XCTAssertNil(limited.summary.cardLimitRemaining)
    }

    func testArchivedWalletRejectsWrites() throws {
        let wallet = try makeWallet()
        let transaction = try makeTransaction(wallet: wallet, amount: "25")
        try repository.setArchived(id: wallet.id, at: Date())

        XCTAssertThrowsError(try makeTransaction(wallet: try currentWallet(wallet.id), amount: "10")) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
        XCTAssertThrowsError(try repository.deleteTransaction(id: transaction.id, operationID: UUID())) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
    }

    // MARK: - Deletion isolation

    func testDeletingIdenticalNameWalletLeavesOtherIntact() throws {
        let first = try makeWallet(name: "Twin")
        let second = try makeWallet(name: "Twin")
        _ = try makeTransaction(wallet: first, amount: "10", category: "A")
        _ = try makeTransaction(wallet: second, amount: "20", category: "B")

        try repository.deleteWallet(id: first.id, operationID: UUID())

        XCTAssertNil(try repository.wallet(id: first.id))
        let survivor = try currentWallet(second.id)
        XCTAssertEqual(survivor.summary.cashExpenseTotal.minorUnits, 2_000)
        let survivorLedger = try repository.ledger(forWallet: second.id)
        XCTAssertEqual(survivorLedger.count, 2)
        XCTAssertTrue(survivorLedger.contains { $0.category == "B" })
        XCTAssertFalse(survivorLedger.contains { $0.category == "A" })
    }

    func testDeletingTransactionRecoversBalance() throws {
        let wallet = try makeWallet()
        let transaction = try makeTransaction(wallet: wallet, kind: .cardExpense, amount: "50")

        try repository.deleteTransaction(id: transaction.id, operationID: UUID())
        let refreshed = try currentWallet(wallet.id)
        XCTAssertEqual(refreshed.summary.cardSpend.minorUnits, 0)
        XCTAssertEqual(refreshed.summary.totalTripSpend.minorUnits, 0)
        XCTAssertEqual(refreshed.summary.cashAvailable.minorUnits, 50_000)
    }

    // MARK: - Failure handling

    func testFailedSaveRollsBackRepositoryMutation() throws {
        let wallet = try makeWallet()
        let transaction = try makeTransaction(wallet: wallet, amount: "25")

        // Inject a save failure by clearing a required attribute on the wallet.
        let managed = try XCTUnwrap(try fetchWalletManaged(id: wallet.id))
        managed.setValue(nil, forKey: "walletName")

        XCTAssertThrowsError(
            try repository.updateTransaction(
                id: transaction.id,
                draft: TransactionDraft(
                    walletID: wallet.id,
                    kind: .cashExpense,
                    amount: money("40", usd),
                    category: "Food",
                    date: SyntheticData.baseDate
                )
            )
        )

        let ledger = try repository.ledger(forWallet: wallet.id)
        XCTAssertEqual(ledger.first { $0.kind == .cashExpense }?.amount.minorUnits, 2_500)
    }

    // MARK: - Persistence

    func testSnapshotsSurviveRelaunch() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Repository-\(UUID().uuidString).sqlite")
        defer {
            for suffix in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
        }

        let firstContainer = TestStoreFactory.sqliteContainer(at: url)
        let firstRepository = CoreDataLedgerRepository(context: firstContainer.viewContext)
        let wallet = try firstRepository.createWallet(WalletDraft(name: "Persisted", currency: usd, openingBalance: money("500", usd)))
        _ = try firstRepository.createTransaction(
            TransactionDraft(walletID: wallet.id, kind: .cashExpense, amount: money("25", usd), category: "Food", date: SyntheticData.baseDate)
        )
        for store in firstContainer.persistentStoreCoordinator.persistentStores {
            try firstContainer.persistentStoreCoordinator.remove(store)
        }

        let secondContainer = TestStoreFactory.sqliteContainer(at: url)
        let secondRepository = CoreDataLedgerRepository(context: secondContainer.viewContext)
        let restored = try XCTUnwrap(try secondRepository.wallet(id: wallet.id))
        XCTAssertEqual(restored.summary.cashAvailable.minorUnits, 47_500)
        XCTAssertEqual(restored.summary.cashExpenseTotal.minorUnits, 2_500)
        XCTAssertEqual(try secondRepository.ledger(forWallet: wallet.id).count, 2)
        for store in secondContainer.persistentStoreCoordinator.persistentStores {
            try secondContainer.persistentStoreCoordinator.remove(store)
        }
    }

    // MARK: - Helpers

    private func fetchWalletManaged(id: UUID) throws -> Wallet? {
        let request = NSFetchRequest<Wallet>(entityName: "Wallet")
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        return try container.viewContext.fetch(request).first
    }
}
