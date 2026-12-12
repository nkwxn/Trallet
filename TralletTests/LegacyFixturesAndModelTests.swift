import CoreData
import MapKit
import XCTest
@testable import Trallet

final class LegacyFixturesAndModelTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var helper: CoreDataHelper!

    override func setUp() {
        super.setUp()
        container = TestStoreFactory.inMemoryContainer()
        helper = CoreDataHelper(context: container.viewContext)
    }

    override func tearDown() {
        helper = nil
        container = nil
        super.tearDown()
    }

    private func transactionCount(for wallet: Wallet) throws -> Int {
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.predicate = NSPredicate(format: "parentWallet == %@", wallet)
        return try container.viewContext.count(for: request)
    }

    private func assertMoney(_ actual: Double, _ expected: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual, expected, accuracy: 0.0001, file: file, line: line)
    }

    func testFixtureLoadsExpectedWalletsAndTransactions() throws {
        let fixture = LegacyWalletFixture.load(into: helper)

        let walletRequest: NSFetchRequest<Wallet> = Wallet.fetchRequest()
        XCTAssertEqual(try container.viewContext.count(for: walletRequest), 4)
        XCTAssertEqual(try transactionCount(for: fixture.domesticWallet), 9)
        XCTAssertEqual(try transactionCount(for: fixture.overseasWallet), 2)
        XCTAssertEqual(try transactionCount(for: fixture.duplicateWalletA), 2)
        XCTAssertEqual(try transactionCount(for: fixture.duplicateWalletB), 2)
    }

    func testWalletRetrievalByIdentityAndCurrencies() {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertTrue(helper.getSpecificWallet(matching: fixture.domesticWallet.objectID) === fixture.domesticWallet)
        XCTAssertEqual(fixture.domesticWallet.walletName, "Domestic Trip")
        XCTAssertEqual(fixture.domesticWallet.walletBaseCurrency, "IDR")
        XCTAssertEqual(fixture.domesticWallet.walletCreditCardCurrency, "IDR")
        XCTAssertEqual(fixture.overseasWallet.walletName, "Overseas Trip")
        XCTAssertEqual(fixture.overseasWallet.walletBaseCurrency, "JPY")
    }

    func testTransactionRelationshipsAndIsolation() throws {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertTrue(fixture.cashExpense.parentWallet === fixture.domesticWallet)
        XCTAssertEqual(fixture.cashExpense.transCategory, "Food")
        XCTAssertNotEqual(fixture.duplicateWalletA.objectID, fixture.duplicateWalletB.objectID)
        XCTAssertEqual(try transactionCount(for: fixture.duplicateWalletA), 2)
        XCTAssertEqual(try transactionCount(for: fixture.duplicateWalletB), 2)
        XCTAssertEqual(try transactionCount(for: fixture.overseasWallet), 2)
    }

    func testIdenticallyNamedWalletsRemainSeparateRecords() {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertEqual(fixture.duplicateWalletA.walletName, "Twin Trip")
        XCTAssertEqual(fixture.duplicateWalletB.walletName, "Twin Trip")
        XCTAssertNotEqual(fixture.duplicateWalletA.objectID, fixture.duplicateWalletB.objectID)
        XCTAssertEqual(fixture.duplicateWalletA.walletBaseBalance, 90, accuracy: 0.0001)
        XCTAssertEqual(fixture.duplicateWalletB.walletBaseBalance, 80, accuracy: 0.0001)
    }

    func testDeleteLookupPredicateMatchesBothIdenticallyNamedWallets() throws {
        _ = LegacyWalletFixture.load(into: helper)

        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.predicate = NSPredicate(format: "parentWallet.walletName MATCHES %@", "Twin Trip")
        let matches = try container.viewContext.fetch(request)

        XCTAssertEqual(matches.count, 4)
        XCTAssertEqual(Set(matches.compactMap { $0.parentWallet?.objectID }).count, 2)
    }

    func testMissingDateRowIsRepresentableAndStored() throws {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertNil(fixture.missingDateExpense.transDateTime)
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.predicate = NSPredicate(format: "transDateTime == nil")
        XCTAssertEqual(try container.viewContext.count(for: request), 1)
    }

    func testMalformedRowsReconcileAsCashExpenses() {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertTrue(helper.updateTransaction(
            for: fixture.cashExpense,
            on: fixture.domesticWallet,
            type: .expense,
            category: "Food",
            date: SyntheticData.baseDate,
            amount: 30_000,
            paymentMethod: .cash
        ))

        assertMoney(fixture.domesticWallet.walletCashTotalExpense, 56_000)
        assertMoney(fixture.domesticWallet.walletCashTotalIncome, 500_000)
        assertMoney(fixture.domesticWallet.walletBaseBalance, 2_444_000)
        assertMoney(fixture.domesticWallet.walletCreditCardExpense, 100_000)
    }

    func testMalformedAttachmentIsPreservedOnEdit() {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertNotNil(fixture.malformedAttachmentExpense.transAttachments)
        XCTAssertNil(fixture.malformedAttachmentExpense.transAttachments as? [UIImage])

        XCTAssertTrue(helper.updateTransaction(
            for: fixture.malformedAttachmentExpense,
            on: fixture.domesticWallet,
            type: .expense,
            category: "Food",
            date: SyntheticData.baseDate,
            amount: 4_000,
            paymentMethod: .cash,
            note: nil,
            attachments: nil
        ))

        XCTAssertNotNil(fixture.malformedAttachmentExpense.transAttachments)
        XCTAssertNil(fixture.malformedAttachmentExpense.transAttachments as? [UIImage])
        assertMoney(fixture.malformedAttachmentExpense.transAmount, 4_000)
    }

    func testLocationFixtureCarriesKeywordAndItem() {
        let fixture = LegacyWalletFixture.load(into: helper)

        XCTAssertEqual(fixture.locationExpense.transLocationKeyword, "Synthetic Place")
        XCTAssertNotNil(fixture.locationExpense.transLocationItem)
    }
}

final class LegacyFixturePersistenceTests: XCTestCase {
    private var storeURL: URL!
    private var firstContainer: NSPersistentContainer?
    private var reopenedContainer: NSPersistentContainer?

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("TralletLegacy-\(UUID().uuidString).sqlite")
    }

    override func tearDown() {
        for container in [firstContainer, reopenedContainer] {
            guard let container = container,
                  let store = container.persistentStoreCoordinator.persistentStores.first else { continue }
            try? container.persistentStoreCoordinator.remove(store)
        }
        firstContainer = nil
        reopenedContainer = nil
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storeURL.path + suffix)
        }
        storeURL = nil
        super.tearDown()
    }

    func testSQLiteFixtureReopensWithIntegrity() throws {
        let firstContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        self.firstContainer = firstContainer
        let firstHelper = CoreDataHelper(context: firstContainer.viewContext)
        LegacyWalletFixture.load(into: firstHelper)

        let reopenedContainer = TestStoreFactory.sqliteContainer(at: storeURL)
        self.reopenedContainer = reopenedContainer
        let context = reopenedContainer.viewContext

        let walletRequest: NSFetchRequest<Wallet> = Wallet.fetchRequest()
        let wallets = try context.fetch(walletRequest)
        XCTAssertEqual(wallets.count, 4)
        XCTAssertEqual(wallets.filter { $0.walletName == "Twin Trip" }.count, 2)

        let transactionRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        let transactions = try context.fetch(transactionRequest)
        XCTAssertEqual(transactions.count, 15)

        let topUpRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        topUpRequest.predicate = NSPredicate(format: "transCategory == %@", "Top up")
        let topUps = try context.fetch(topUpRequest)
        XCTAssertEqual(topUps.count, 1)
        let topUp = try XCTUnwrap(topUps.first)
        XCTAssertEqual(topUp.transAmount, 500_000, accuracy: 0.0001)
        XCTAssertEqual(topUp.transType, "Income")

        let missingDateRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        missingDateRequest.predicate = NSPredicate(format: "transDateTime == nil")
        XCTAssertEqual(try context.count(for: missingDateRequest), 1)

        let malformedMethodRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        malformedMethodRequest.predicate = NSPredicate(format: "transPaymentMethod == nil AND transType == %@", "Expense")
        XCTAssertEqual(try context.count(for: malformedMethodRequest), 1)

        let attachmentRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        attachmentRequest.predicate = NSPredicate(format: "transAttachments != nil")
        XCTAssertEqual(try context.count(for: attachmentRequest), 1)

        let customCategoryRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        customCategoryRequest.predicate = NSPredicate(format: "transCategory == %@", "Souvenirs")
        XCTAssertEqual(try context.count(for: customCategoryRequest), 1)
    }
}
