import CoreData
import XCTest
@testable import Trallet

final class PersistenceIntegrationTests: XCTestCase {
    private var storeURL: URL!
    private var firstContainer: NSPersistentContainer?
    private var reopenedContainer: NSPersistentContainer?

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("TralletTests-\(UUID().uuidString).sqlite")
    }

    override func tearDown() {
        for container in [firstContainer, reopenedContainer] {
            guard let container = container,
                  let store = container.persistentStoreCoordinator.persistentStores.first else { continue }
            try? container.persistentStoreCoordinator.remove(store)
        }
        firstContainer = nil
        reopenedContainer = nil
        removeStoreFiles()
        storeURL = nil
        super.tearDown()
    }

    private func removeStoreFiles() {
        guard let storeURL = storeURL else { return }
        let fileManager = FileManager.default
        for suffix in ["", "-wal", "-shm"] {
            try? fileManager.removeItem(atPath: storeURL.path + suffix)
        }
    }

    func testEditedValuesSurviveStoreReopen() throws {
        let firstContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        self.firstContainer = firstContainer
        let firstHelper = CoreDataHelper(context: firstContainer.viewContext)
        let wallet = SyntheticData.wallet(helper: firstHelper, name: "Relaunch Trip", openingCash: 500)
        let transaction = SyntheticData.transaction(helper: firstHelper, wallet: wallet, amount: 25)

        XCTAssertTrue(firstHelper.updateTransaction(
            for: transaction,
            on: wallet,
            type: .expense,
            category: "Transport",
            date: SyntheticData.baseDate,
            amount: 40,
            paymentMethod: .cash,
            note: "Edited note"
        ))

        let reopenedContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        self.reopenedContainer = reopenedContainer
        let reopenedContext = reopenedContainer.viewContext

        let transactionRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        let transactions = try reopenedContext.fetch(transactionRequest)
        let persistedTransaction = try XCTUnwrap(transactions.first(where: { $0.transCategory == "Transport" }))
        XCTAssertEqual(persistedTransaction.transAmount, 40, accuracy: 0.0001)
        XCTAssertEqual(persistedTransaction.transNotes, "Edited note")

        let walletRequest: NSFetchRequest<Wallet> = Wallet.fetchRequest()
        let wallets = try reopenedContext.fetch(walletRequest)
        let persistedWallet = try XCTUnwrap(wallets.first)
        XCTAssertEqual(persistedWallet.walletBaseBalance, 460, accuracy: 0.0001)
        XCTAssertEqual(persistedWallet.walletCashTotalExpense, 40, accuracy: 0.0001)
    }
}
