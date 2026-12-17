import CoreData
import XCTest
@testable import Trallet

@MainActor
final class InsightsViewModelTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!
    private let usd = CurrencyMetadata(code: "USD")!
    private let date = Date(timeIntervalSince1970: 1_700_000_000)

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

    private func money(_ major: String) -> Money {
        try! Money(
            exactMajor: Decimal(string: major, locale: Locale(identifier: "en_US_POSIX"))!,
            currency: usd
        )
    }

    private func makeModel(walletID: UUID) -> InsightsViewModel {
        let repo = repository!
        return InsightsViewModel(
            walletID: walletID,
            walletProvider: { try repo.wallet(id: walletID) },
            ledgerProvider: { try repo.ledger(forWallet: walletID) }
        )
    }

    private func loadedReport(from model: InsightsViewModel) -> SpendingReport? {
        guard case .loaded(let report, _) = model.state else { return nil }
        return report
    }

    // MARK: - State transitions

    func testInitialStateIsLoadingAndRefreshLoadsWalletReport() throws {
        let wallet = try repository.createWallet(WalletDraft(
            name: "Insights Trip",
            currency: usd,
            openingBalance: money("500")
        ))
        let model = makeModel(walletID: wallet.id)
        XCTAssertEqual(model.state, .loading)

        model.refresh()

        let report = try XCTUnwrap(loadedReport(from: model))
        XCTAssertEqual(report.walletID, wallet.id)
        XCTAssertEqual(report.walletName, "Insights Trip")
        XCTAssertEqual(report.totalExpenses, money("0"))
    }

    func testMissingWalletFailsWithRecoverableMessage() {
        let model = makeModel(walletID: UUID())
        model.refresh()

        guard case .failed(let message) = model.state else {
            return XCTFail("Expected failed state")
        }
        XCTAssertEqual(message, "This wallet is no longer available.")
    }

    func testRepositoryFailureReplacesStaleLoadedData() throws {
        let wallet = try repository.createWallet(WalletDraft(
            name: "Failure Trip",
            currency: usd,
            openingBalance: money("100")
        ))
        var shouldFail = false
        let model = InsightsViewModel(
            walletID: wallet.id,
            walletProvider: {
                if shouldFail { throw RepositoryError.storage }
                return try self.repository.wallet(id: wallet.id)
            },
            ledgerProvider: { try self.repository.ledger(forWallet: wallet.id) }
        )

        model.refresh()
        XCTAssertNotNil(loadedReport(from: model))

        shouldFail = true
        model.refresh()
        guard case .failed(let message) = model.state else {
            return XCTFail("Expected failed state instead of stale data")
        }
        XCTAssertEqual(
            message,
            "Couldn't load insights. Your transactions are unchanged. Please try again."
        )
    }

    // MARK: - Committed-data synchronization

    func testRefreshReflectsCreateEditAndDeleteImmediately() throws {
        let wallet = try repository.createWallet(WalletDraft(
            name: "Sync Trip",
            currency: usd,
            openingBalance: money("500")
        ))
        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .topUp,
            amount: money("100"),
            category: "Top up",
            date: date
        ))
        let cash = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money("75"),
            category: "Food",
            date: date,
            paymentMethod: .cash
        ))
        let card = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cardExpense,
            amount: money("50"),
            category: "Transport",
            date: date,
            paymentMethod: .card
        ))
        let model = makeModel(walletID: wallet.id)

        model.refresh()
        var report = try XCTUnwrap(loadedReport(from: model))
        XCTAssertEqual(report.totalExpenses, money("125"))
        XCTAssertEqual(report.cashExpenses, money("75"))
        XCTAssertEqual(report.cardExpenses, money("50"))
        XCTAssertEqual(report.cashPercentage?.percent, Decimal(60))
        XCTAssertEqual(report.cardPercentage?.percent, Decimal(40))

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
        model.refresh()
        report = try XCTUnwrap(loadedReport(from: model))
        XCTAssertEqual(report.totalExpenses, money("130"))
        XCTAssertEqual(report.cashExpenses, money("80"))

        try repository.deleteTransaction(id: card.id, operationID: UUID())
        model.refresh()
        report = try XCTUnwrap(loadedReport(from: model))
        XCTAssertEqual(report.totalExpenses, money("80"))
        XCTAssertEqual(report.cashExpenses, money("80"))
        XCTAssertEqual(report.cardExpenses, money("0"))
        XCTAssertEqual(report.categories.map(\.category), ["Food"])
    }

    func testArchivedWalletLoadsReadOnlyReport() throws {
        let wallet = try repository.createWallet(WalletDraft(
            name: "Archived Trip",
            currency: usd,
            openingBalance: money("100")
        ))
        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money("12"),
            category: "Food",
            date: date,
            paymentMethod: .cash
        ))
        try repository.setArchived(id: wallet.id, at: date)

        let model = makeModel(walletID: wallet.id)
        model.refresh()

        guard case .loaded(let report, let snapshot) = model.state else {
            return XCTFail("Expected loaded archived report")
        }
        XCTAssertTrue(report.isArchived)
        XCTAssertTrue(snapshot.isArchived)
        XCTAssertEqual(report.totalExpenses, money("12"))
    }

    func testBudgetChangesDoNotAffectInsightsReport() throws {
        let wallet = try repository.createWallet(WalletDraft(
            name: "Budget Trip",
            currency: usd,
            openingBalance: money("100")
        ))
        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cardExpense,
            amount: money("30"),
            category: "Food",
            date: date,
            paymentMethod: .card
        ))
        let model = makeModel(walletID: wallet.id)
        model.refresh()
        let before = try XCTUnwrap(loadedReport(from: model))

        try repository.setBudget(id: wallet.id, budget: money("10"))
        model.refresh()
        let after = try XCTUnwrap(loadedReport(from: model))

        XCTAssertEqual(before, after)
        XCTAssertEqual(after.totalExpenses, money("30"))
    }
}
