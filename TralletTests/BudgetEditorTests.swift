import CoreData
import XCTest
@testable import Trallet

@MainActor
final class BudgetEditorTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!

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

    // MARK: - Fixtures

    private func currency(_ code: String) -> CurrencyMetadata {
        CurrencyMetadata(code: code)!
    }

    private func money(_ minor: Int64, _ code: String = "USD") -> Money {
        Money(minorUnits: minor, currency: currency(code))
    }

    private func makeWallet(name: String = "Trip", currency code: String = "USD", opening: Int64 = 50_000) throws -> WalletSnapshot {
        try repository.createWallet(WalletDraft(
            name: name,
            currency: currency(code),
            openingBalance: money(opening, code)
        ))
    }

    @discardableResult
    private func addTransaction(
        wallet: WalletSnapshot,
        kind: TransactionKind,
        amount: Int64,
        category: String = "Food"
    ) throws -> TransactionSnapshot {
        try repository.createTransaction(TransactionDraft(
            operationID: UUID(),
            walletID: wallet.id,
            kind: kind,
            amount: Money(minorUnits: amount, currency: wallet.currency),
            category: category,
            date: SyntheticData.baseDate,
            paymentMethod: PaymentMethod.forKind(kind)
        ))
    }

    private func makeModel(walletID: UUID) throws -> BudgetViewModel {
        let snapshot = try XCTUnwrap(try repository.wallet(id: walletID))
        let repo = repository!
        return BudgetViewModel(
            wallet: snapshot,
            walletRepository: repo,
            ledgerProvider: { try repo.ledger(forWallet: walletID) },
            locale: enUS
        )
    }

    private var enUS: Locale { Locale(identifier: "en_US") }

    private func makeModel(walletID: UUID, repository: WalletRepositoryProtocol) throws -> BudgetViewModel {
        let snapshot = try XCTUnwrap(try repository.wallet(id: walletID))
        let repo = self.repository!
        return BudgetViewModel(
            wallet: snapshot,
            walletRepository: repository,
            ledgerProvider: { try repo.ledger(forWallet: walletID) },
            locale: enUS
        )
    }

    // MARK: - Create, edit, remove

    func testCreateBudgetPersists() throws {
        let wallet = try makeWallet()
        let model = try makeModel(walletID: wallet.id)
        XCTAssertFalse(model.hasBudget)
        XCTAssertFalse(model.canSave)

        model.draftText = "400"
        XCTAssertEqual(model.draft, money(40_000))
        XCTAssertEqual(model.preview?.budgetRemaining, money(40_000))
        XCTAssertTrue(model.canSave)

        XCTAssertTrue(model.save())
        let stored = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(stored.budget, money(40_000))
        XCTAssertEqual(model.wallet.budget, money(40_000))
        XCTAssertFalse(model.hasUnsavedChanges)
    }

    func testEditBudgetPrefillsExactExistingAmount() throws {
        let wallet = try makeWallet()
        try repository.setBudget(id: wallet.id, budget: money(123_456))
        let model = try makeModel(walletID: wallet.id)

        let prefilled = try Money.parse(model.draftText, currency: wallet.currency, locale: enUS)
        XCTAssertEqual(prefilled, money(123_456))
        XCTAssertFalse(model.hasUnsavedChanges)
        XCTAssertFalse(model.canSave)

        model.draftText = "2345.67"
        XCTAssertTrue(model.canSave)
        XCTAssertTrue(model.save())
        XCTAssertEqual(try repository.wallet(id: wallet.id)?.budget, money(234_567))
    }

    func testRemoveBudgetKeepsWalletAndTransactions() throws {
        let wallet = try makeWallet()
        try addTransaction(wallet: wallet, kind: .cashExpense, amount: 2_500)
        try repository.setBudget(id: wallet.id, budget: money(40_000))
        let before = try XCTUnwrap(try repository.wallet(id: wallet.id))
        let entriesBefore = try repository.ledger(forWallet: wallet.id)

        let model = try makeModel(walletID: wallet.id)
        XCTAssertTrue(model.canRemove)
        XCTAssertTrue(model.removeBudget())

        let after = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertNil(after.budget)
        XCTAssertEqual(after.summary.cashAvailable, before.summary.cashAvailable)
        XCTAssertEqual(after.summary.totalTripSpend, before.summary.totalTripSpend)
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id), entriesBefore)
        XCTAssertFalse(model.hasBudget)
    }

    // MARK: - Validation

    func testInvalidDraftsAreRejectedWithoutSaving() throws {
        let wallet = try makeWallet()
        let model = try makeModel(walletID: wallet.id)

        let invalidInputs = ["abc", "-5", "0", "0.00", "12.345", "1.2.3", "99999999999999999999"]
        for input in invalidInputs {
            model.draftText = input
            XCTAssertNil(model.draft, "Expected \(input) to be rejected")
            XCTAssertNotNil(model.validationMessage, "Expected a message for \(input)")
            XCTAssertNil(model.preview)
            XCTAssertFalse(model.canSave)
            XCTAssertFalse(model.save(), "Expected save to fail for \(input)")
        }
        XCTAssertNil(try repository.wallet(id: wallet.id)?.budget)
    }

    func testEmptyInputNeverSaves() throws {
        let wallet = try makeWallet()
        let model = try makeModel(walletID: wallet.id)
        model.draftText = ""
        XCTAssertFalse(model.save())
        XCTAssertFalse(model.canSave)
        XCTAssertNil(try repository.wallet(id: wallet.id)?.budget)
    }

    func testCurrencyPrecisionIsHonoredPerCurrency() throws {
        let cases: [(code: String, valid: String, invalid: String, expectedMinor: Int64)] = [
            ("USD", "12.50", "12.505", 1_250),
            ("SGD", "12.5", "12.505", 1_250),
            ("IDR", "15000", "15000.555", 1_500_000),
            ("JPY", "500", "500.5", 500),
            ("KWD", "12.345", "12.3456", 12_345)
        ]

        for testCase in cases {
            let wallet = try makeWallet(name: "Trip \(testCase.code)", currency: testCase.code, opening: 0)
            let model = try makeModel(walletID: wallet.id)

            model.draftText = testCase.invalid
            XCTAssertNil(model.draft, "\(testCase.code) should reject \(testCase.invalid)")
            XCTAssertNotNil(model.validationMessage)
            XCTAssertFalse(model.canSave)

            model.draftText = testCase.valid
            XCTAssertEqual(model.draft?.minorUnits, testCase.expectedMinor, "\(testCase.code) should accept \(testCase.valid)")
            XCTAssertNil(model.validationMessage)
            XCTAssertTrue(model.canSave)
            XCTAssertTrue(model.save())
            XCTAssertEqual(try repository.wallet(id: wallet.id)?.budget?.minorUnits, testCase.expectedMinor)
        }
    }

    func testCurrencyMismatchIsRejectedByRepository() throws {
        let wallet = try makeWallet()
        XCTAssertThrowsError(try repository.setBudget(id: wallet.id, budget: money(40_000, "EUR"))) { error in
            XCTAssertEqual(error as? RepositoryError, .validation(.amountCurrencyMismatch))
        }
        XCTAssertNil(try repository.wallet(id: wallet.id)?.budget)
    }

    func testRepositoryRejectsZeroAndNegativeBudgets() throws {
        let wallet = try makeWallet()
        for minor in [Int64(0), Int64(-1), Int64.min] {
            XCTAssertThrowsError(try repository.setBudget(id: wallet.id, budget: money(minor))) { error in
                XCTAssertEqual(error as? RepositoryError, .validation(.nonPositiveAmount))
            }
        }
        XCTAssertNil(try repository.wallet(id: wallet.id)?.budget)
    }

    // MARK: - Financial correctness

    func testZeroSpendingWalletShowsFullBudgetRemaining() throws {
        let wallet = try makeWallet()
        let model = try makeModel(walletID: wallet.id)
        model.draftText = "400"

        let preview = try XCTUnwrap(model.preview)
        XCTAssertEqual(preview.totalTripSpend, money(0))
        XCTAssertEqual(preview.budgetRemaining, money(40_000))
        XCTAssertEqual(preview.percentUsed, 0)
        XCTAssertEqual(preview.status, .onTrack)
    }

    func testExactBudgetConsumption() throws {
        let wallet = try makeWallet()
        try addTransaction(wallet: wallet, kind: .cashExpense, amount: 20_000)
        try addTransaction(wallet: wallet, kind: .cardExpense, amount: 20_000)
        let model = try makeModel(walletID: wallet.id)
        model.draftText = "400"

        let preview = try XCTUnwrap(model.preview)
        XCTAssertEqual(preview.totalTripSpend, money(40_000))
        XCTAssertEqual(preview.budgetRemaining, money(0))
        XCTAssertEqual(preview.status, .fullyConsumed)
        XCTAssertEqual(preview.percentUsed, 100)
    }

    func testOverBudgetPreviewPreservesActualPercentage() throws {
        let wallet = try makeWallet()
        try addTransaction(wallet: wallet, kind: .cashExpense, amount: 25_000)
        try addTransaction(wallet: wallet, kind: .cardExpense, amount: 20_000)
        let model = try makeModel(walletID: wallet.id)
        model.draftText = "400"

        let preview = try XCTUnwrap(model.preview)
        XCTAssertEqual(preview.status, .exceeded)
        XCTAssertEqual(preview.percentUsed, Decimal(string: "112.5"))
        XCTAssertEqual(preview.visualProgress, 1)
        XCTAssertEqual(preview.overBudgetAmount, money(5_000))
        XCTAssertEqual(preview.budgetRemaining, money(-5_000))
    }

    func testFundingIsExcludedFromBudgetConsumption() throws {
        let wallet = try makeWallet()
        try addTransaction(wallet: wallet, kind: .cashExpense, amount: 7_500)
        try addTransaction(wallet: wallet, kind: .cardExpense, amount: 5_000)
        try addTransaction(wallet: wallet, kind: .topUp, amount: 10_000, category: "Top up")

        let model = try makeModel(walletID: wallet.id)
        model.draftText = "400"
        XCTAssertTrue(model.save())

        let stored = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(stored.summary.cashAvailable, money(52_500)) // 500 opening + 100 top-up - 75 cash
        XCTAssertEqual(stored.summary.totalTripSpend, money(12_500))
        XCTAssertEqual(stored.summary.budgetRemaining, money(27_500))
        XCTAssertEqual(stored.summary.overBudget, false)
        let progress = try XCTUnwrap(model.preview)
        XCTAssertEqual(progress.percentUsed, Decimal(string: "31.25"))
    }

    func testBudgetRecalculatesAfterTransactionCreateEditAndDelete() throws {
        let wallet = try makeWallet()
        try repository.setBudget(id: wallet.id, budget: money(40_000))

        // Create cash expense 50.
        let cashExpense = try addTransaction(wallet: wallet, kind: .cashExpense, amount: 5_000)
        try addTransaction(wallet: wallet, kind: .cardExpense, amount: 5_000)
        var model = try makeModel(walletID: wallet.id)
        XCTAssertEqual(model.preview?.totalTripSpend, money(10_000))
        XCTAssertEqual(model.preview?.budgetRemaining, money(30_000))
        XCTAssertEqual(model.preview?.percentUsed, Decimal(string: "25"))

        // Edit cash expense 50 -> 80.
        _ = try repository.updateTransaction(id: cashExpense.id, draft: TransactionDraft(
            operationID: UUID(),
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money(8_000),
            category: "Food",
            date: SyntheticData.baseDate,
            paymentMethod: .cash
        ))
        model = try makeModel(walletID: wallet.id)
        XCTAssertEqual(model.preview?.totalTripSpend, money(13_000))
        XCTAssertEqual(model.preview?.budgetRemaining, money(27_000))
        XCTAssertEqual(model.preview?.percentUsed, Decimal(string: "32.5"))
        let afterEdit = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(afterEdit.summary.cashAvailable, money(42_000)) // 500 - 80

        // Delete the card expense 50.
        let entries = try repository.ledger(forWallet: wallet.id)
        let cardEntry = try XCTUnwrap(entries.first { $0.kind == .cardExpense })
        try repository.deleteTransaction(id: cardEntry.id, operationID: UUID())
        model = try makeModel(walletID: wallet.id)
        XCTAssertEqual(model.preview?.totalTripSpend, money(8_000))
        XCTAssertEqual(model.preview?.budgetRemaining, money(32_000))
        XCTAssertEqual(model.preview?.percentUsed, Decimal(string: "20"))
        let afterDelete = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(afterDelete.summary.budgetRemaining, money(32_000))
    }

    func testBudgetMutationDoesNotAlterTransactionsOrFunding() throws {
        let wallet = try makeWallet()
        try addTransaction(wallet: wallet, kind: .cashExpense, amount: 2_500)
        try addTransaction(wallet: wallet, kind: .topUp, amount: 10_000, category: "Top up")
        let before = try XCTUnwrap(try repository.wallet(id: wallet.id))
        let entriesBefore = try repository.ledger(forWallet: wallet.id)

        let model = try makeModel(walletID: wallet.id)
        model.draftText = "400"
        XCTAssertTrue(model.save())

        let after = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(after.summary.cashAvailable, before.summary.cashAvailable)
        XCTAssertEqual(after.summary.cashExpenseTotal, before.summary.cashExpenseTotal)
        XCTAssertEqual(after.summary.cardSpend, before.summary.cardSpend)
        XCTAssertEqual(after.summary.totalTripSpend, before.summary.totalTripSpend)
        XCTAssertEqual(after.summary.incomeTotal, before.summary.incomeTotal)
        XCTAssertEqual(try repository.ledger(forWallet: wallet.id), entriesBefore)
    }

    // MARK: - Archive rules

    func testArchivedWalletRejectsBudgetMutationsAndRetainsBudget() throws {
        let wallet = try makeWallet()
        try repository.setBudget(id: wallet.id, budget: money(40_000))
        try repository.setArchived(id: wallet.id, at: SyntheticData.baseDate)

        XCTAssertThrowsError(try repository.setBudget(id: wallet.id, budget: money(50_000))) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }
        XCTAssertThrowsError(try repository.setBudget(id: wallet.id, budget: nil)) { error in
            XCTAssertEqual(error as? RepositoryError, .archivedReadOnly)
        }

        let model = try makeModel(walletID: wallet.id)
        XCTAssertTrue(model.isReadOnly)
        XCTAssertFalse(model.canSave)
        XCTAssertFalse(model.canRemove)
        XCTAssertFalse(model.save())
        XCTAssertFalse(model.removeBudget())
        XCTAssertEqual(try repository.wallet(id: wallet.id)?.budget, money(40_000))
    }

    func testRestoredWalletAllowsBudgetEditing() throws {
        let wallet = try makeWallet()
        try repository.setArchived(id: wallet.id, at: SyntheticData.baseDate)
        try repository.setArchived(id: wallet.id, at: nil)

        let model = try makeModel(walletID: wallet.id)
        XCTAssertFalse(model.isReadOnly)
        model.draftText = "250"
        XCTAssertTrue(model.save())
        XCTAssertEqual(try repository.wallet(id: wallet.id)?.budget, money(25_000))
    }

    // MARK: - Save failure and cancellation

    private final class FailingBudgetRepository: WalletRepositoryProtocol {
        var snapshot: WalletSnapshot
        private(set) var setBudgetCalls = 0

        init(snapshot: WalletSnapshot) {
            self.snapshot = snapshot
        }

        func createWallet(_ draft: WalletDraft) throws -> WalletSnapshot { throw RepositoryError.storage }
        func wallet(id: UUID) throws -> WalletSnapshot? { id == snapshot.id ? snapshot : nil }
        func wallets() throws -> [WalletSnapshot] { [snapshot] }
        func updateWallet(id: UUID, metadata: WalletMetadataUpdate) throws { throw RepositoryError.storage }
        func deleteWallet(id: UUID, operationID: UUID) throws { throw RepositoryError.storage }
        func setBudget(id: UUID, budget: Money?) throws {
            setBudgetCalls += 1
            throw RepositoryError.storage
        }
        func setArchived(id: UUID, at date: Date?) throws { throw RepositoryError.storage }
    }

    func testFailedSavePreservesCommittedBudgetAndDraft() throws {
        let wallet = try makeWallet()
        try repository.setBudget(id: wallet.id, budget: money(10_000))
        let committed = try XCTUnwrap(try repository.wallet(id: wallet.id))
        let failing = FailingBudgetRepository(snapshot: committed)
        let model = try makeModel(walletID: wallet.id, repository: failing)

        model.draftText = "250"
        XCTAssertFalse(model.save())
        XCTAssertEqual(failing.setBudgetCalls, 1)
        XCTAssertNotNil(model.errorMessage)
        XCTAssertEqual(model.phase, .editing)
        XCTAssertEqual(model.wallet.budget, money(10_000))
        XCTAssertEqual(model.draftText, "250")
        XCTAssertEqual(model.draft, money(25_000))
        XCTAssertTrue(model.canSave)

        // Retry is possible and still targets the committed value.
        XCTAssertFalse(model.save())
        XCTAssertEqual(failing.setBudgetCalls, 2)
        XCTAssertEqual(try repository.wallet(id: wallet.id)?.budget, money(10_000))
    }

    func testCancelPreservesCommittedBudget() throws {
        let wallet = try makeWallet()
        try repository.setBudget(id: wallet.id, budget: money(10_000))
        let model = try makeModel(walletID: wallet.id)

        model.draftText = "250"
        XCTAssertTrue(model.hasUnsavedChanges)
        // Cancel simply discards the model; nothing was persisted.
        XCTAssertEqual(try repository.wallet(id: wallet.id)?.budget, money(10_000))

        let reopened = try makeModel(walletID: wallet.id)
        XCTAssertEqual(reopened.draft, money(10_000))
        XCTAssertFalse(reopened.hasUnsavedChanges)
    }

    // MARK: - Persistence across relaunch

    func testBudgetPersistsAcrossStoreReopen() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("trallet-budget-\(UUID().uuidString).sqlite")
        defer {
            for suffix in ["", "-wal", "-shm"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }

        let firstContainer = TestStoreFactory.sqliteContainer(at: url)
        let firstRepository = CoreDataLedgerRepository(context: firstContainer.viewContext)
        let wallet = try firstRepository.createWallet(WalletDraft(
            name: "Relaunch Trip",
            currency: currency("SGD"),
            openingBalance: money(50_000, "SGD")
        ))
        let model = BudgetViewModel(
            wallet: wallet,
            walletRepository: firstRepository,
            ledgerProvider: { try firstRepository.ledger(forWallet: wallet.id) },
            locale: enUS
        )
        model.draftText = "400"
        XCTAssertTrue(model.save())

        let reopenedContainer = TestStoreFactory.sqliteContainer(at: url)
        let reopenedRepository = CoreDataLedgerRepository(context: reopenedContainer.viewContext)
        let stored = try XCTUnwrap(try reopenedRepository.wallet(id: wallet.id))
        XCTAssertEqual(stored.budget, money(40_000, "SGD"))
        XCTAssertEqual(stored.summary.budgetRemaining, money(40_000, "SGD"))
    }
}
