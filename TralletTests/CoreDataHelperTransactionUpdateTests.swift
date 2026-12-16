import CoreData
import MapKit
import UIKit
import XCTest
@testable import Trallet

final class CoreDataHelperTransactionUpdateTests: XCTestCase {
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

    private func update(
        _ transaction: Transaction,
        on wallet: Wallet,
        amount: Double,
        type: TransactionType = .expense,
        category: String = "Food",
        method: WalletStatusType = .cash,
        date: Date = SyntheticData.baseDate,
        notes: String? = nil
    ) -> Bool {
        helper.updateTransaction(
            for: transaction,
            on: wallet,
            type: type,
            category: category,
            date: date,
            amount: amount,
            paymentMethod: method,
            note: notes
        )
    }

    private func assertMoney(_ actual: Double, _ expected: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual, expected, accuracy: 0.0001, file: file, line: line)
    }

    func testIncreasingExpenseUpdatesBalanceAndCashExpense() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        assertMoney(wallet.walletBaseBalance, 475)
        XCTAssertTrue(update(transaction, on: wallet, amount: 40))

        assertMoney(wallet.walletBaseBalance, 460)
        assertMoney(wallet.walletCashTotalExpense, 40)
        assertMoney(transaction.transAmount, 40)
    }

    func testDecreasingExpenseRestoresBalance() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 40)

        XCTAssertTrue(update(transaction, on: wallet, amount: 25))

        assertMoney(wallet.walletBaseBalance, 475)
        assertMoney(wallet.walletCashTotalExpense, 25)
    }

    func testUpdatingIncomeReflectsDifference() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let income = SyntheticData.transaction(helper: helper, wallet: wallet, type: .income, category: "Top up", amount: 100)

        XCTAssertTrue(update(income, on: wallet, amount: 150, type: .income, category: "Top up"))

        assertMoney(wallet.walletBaseBalance, 650)
        assertMoney(wallet.walletCashTotalIncome, 150)
        XCTAssertNil(income.transPaymentMethod)
    }

    func testChangingExpenseToIncomeMovesAmount() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        XCTAssertTrue(update(transaction, on: wallet, amount: 25, type: .income, category: "Top up"))

        assertMoney(wallet.walletBaseBalance, 525)
        assertMoney(wallet.walletCashTotalIncome, 25)
        assertMoney(wallet.walletCashTotalExpense, 0)
        XCTAssertEqual(transaction.transType, "Income")
    }

    func testChangingCashExpenseToCreditCard() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500, creditCardCurrency: "USD", creditCardLimit: 1000)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        XCTAssertTrue(update(transaction, on: wallet, amount: 25, method: .cc))

        assertMoney(wallet.walletBaseBalance, 500)
        assertMoney(wallet.walletCashTotalExpense, 0)
        assertMoney(wallet.walletCreditCardExpense, 25)
        XCTAssertEqual(transaction.transPaymentMethod, "Credit Card")
    }

    func testChangingCreditCardExpenseToCash() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500, creditCardCurrency: "USD", creditCardLimit: 1000)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25, paymentMethod: .cc)

        XCTAssertTrue(update(transaction, on: wallet, amount: 25, method: .cash))

        assertMoney(wallet.walletBaseBalance, 475)
        assertMoney(wallet.walletCreditCardExpense, 0)
        assertMoney(wallet.walletCashTotalExpense, 25)
    }

    func testUpdatingCategoryDateAndNotesPersistAndRegroupHistory() throws {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let first = SyntheticData.transaction(helper: helper, wallet: wallet, date: SyntheticData.baseDate, amount: 25)
        let second = SyntheticData.transaction(helper: helper, wallet: wallet, date: SyntheticData.baseDate.addingTimeInterval(86_400), amount: 10)

        XCTAssertEqual(helper.getTransactionsHeader(for: wallet).count, 3)

        XCTAssertTrue(update(
            second,
            on: wallet,
            amount: 10,
            category: "Transport",
            date: SyntheticData.baseDate,
            notes: "Synthetic note"
        ))

        XCTAssertEqual(second.transCategory, "Transport")
        XCTAssertEqual(second.transNotes, "Synthetic note")
        XCTAssertEqual(second.transDateTime, SyntheticData.baseDate)
        XCTAssertEqual(helper.getTransactionsHeader(for: wallet).count, 2)
        let sections = helper.readAllTransactions(for: wallet)
        let headers = helper.getTransactionsHeader(for: wallet)
        let baseDay = Calendar.current.startOfDay(for: SyntheticData.baseDate)
        let sectionIndex = try XCTUnwrap(headers.firstIndex(of: baseDay))
        XCTAssertEqual(sections[sectionIndex].count, 2)
        XCTAssertTrue(sections[sectionIndex].contains(first))
    }

    func testSavingUnchangedTransactionIsIdempotent() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        XCTAssertTrue(update(transaction, on: wallet, amount: 25))

        assertMoney(wallet.walletBaseBalance, 475)
        assertMoney(wallet.walletCashTotalExpense, 25)
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        XCTAssertEqual(try container.viewContext.count(for: request), 2)
    }

    func testRepeatedEditsDoNotAccumulate() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        XCTAssertTrue(update(transaction, on: wallet, amount: 40))
        XCTAssertTrue(update(transaction, on: wallet, amount: 30))
        XCTAssertTrue(update(transaction, on: wallet, amount: 55))

        assertMoney(wallet.walletBaseBalance, 445)
        assertMoney(wallet.walletCashTotalExpense, 55)
    }

    func testFailedSaveRollsBackAllChanges() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)
        wallet.setValue(nil, forKey: "walletName")

        XCTAssertFalse(update(transaction, on: wallet, amount: 40))

        assertMoney(transaction.transAmount, 25)
        assertMoney(wallet.walletBaseBalance, 475)
        assertMoney(wallet.walletCashTotalExpense, 25)
        XCTAssertEqual(wallet.walletName, "Trip")
        XCTAssertFalse(container.viewContext.hasChanges)
    }

    func testEditingOneWalletDoesNotAffectAnother() {
        let firstWallet = SyntheticData.wallet(helper: helper, name: "Trip", openingCash: 500)
        let secondWallet = SyntheticData.wallet(helper: helper, name: "Trip", openingCash: 500)
        let firstTransaction = SyntheticData.transaction(helper: helper, wallet: firstWallet, amount: 25)
        SyntheticData.transaction(helper: helper, wallet: secondWallet, amount: 10)

        XCTAssertTrue(update(firstTransaction, on: firstWallet, amount: 40))

        assertMoney(firstWallet.walletBaseBalance, 460)
        assertMoney(firstWallet.walletCashTotalExpense, 40)
        assertMoney(secondWallet.walletBaseBalance, 490)
        assertMoney(secondWallet.walletCashTotalExpense, 10)
    }

    func testOpeningBalanceCannotBeEdited() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        guard let opening = helper.transactionsArray.first(where: { $0.transCategory == "Opening Balance" }) else {
            XCTFail("Opening balance entry missing from fixture")
            return
        }

        XCTAssertFalse(update(opening, on: wallet, amount: 999, type: .income, category: "Opening Balance"))

        assertMoney(opening.transAmount, 500)
        assertMoney(wallet.walletBaseBalance, 500)
    }

    func testNonPositiveAmountsRejected() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)

        XCTAssertFalse(update(transaction, on: wallet, amount: 0))
        XCTAssertFalse(update(transaction, on: wallet, amount: -5))

        assertMoney(transaction.transAmount, 25)
        assertMoney(wallet.walletBaseBalance, 475)
    }

    func testTransactionFromAnotherWalletRejected() {
        let firstWallet = SyntheticData.wallet(helper: helper, name: "First", openingCash: 500)
        let secondWallet = SyntheticData.wallet(helper: helper, name: "Second", openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: firstWallet, amount: 25)

        XCTAssertFalse(update(transaction, on: secondWallet, amount: 40))

        assertMoney(transaction.transAmount, 25)
        assertMoney(firstWallet.walletBaseBalance, 475)
        assertMoney(secondWallet.walletBaseBalance, 500)
    }

    func testNotesAttachmentsAndLocationAreUpdated() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: -37.8136, longitude: 144.9631))
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = "Synthetic Place"

        let didUpdate = helper.updateTransaction(
            for: transaction,
            on: wallet,
            type: .expense,
            category: "Food",
            date: SyntheticData.baseDate,
            amount: 25,
            paymentMethod: .cash,
            location: mapItem,
            note: "Refund line",
            attachments: [image]
        )

        XCTAssertTrue(didUpdate)
        XCTAssertEqual(transaction.transNotes, "Refund line")
        XCTAssertEqual(transaction.transLocationKeyword, "Synthetic Place")
        XCTAssertNotNil(transaction.transAttachments)
        XCTAssertEqual((transaction.transAttachments as? [UIImage])?.count, 1)
    }

    func testNilAttachmentsPreserveExistingAttachments() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)
        let transaction = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { _ in }

        XCTAssertTrue(helper.updateTransaction(
            for: transaction,
            on: wallet,
            type: .expense,
            category: "Food",
            date: SyntheticData.baseDate,
            amount: 25,
            paymentMethod: .cash,
            note: nil,
            attachments: [image]
        ))
        XCTAssertEqual((transaction.transAttachments as? [UIImage])?.count, 1)

        XCTAssertTrue(helper.updateTransaction(
            for: transaction,
            on: wallet,
            type: .expense,
            category: "Food",
            date: SyntheticData.baseDate,
            amount: 30,
            paymentMethod: .cash,
            note: nil,
            attachments: nil
        ))
        XCTAssertEqual((transaction.transAttachments as? [UIImage])?.count, 1)
        assertMoney(transaction.transAmount, 30)
    }

    func testCashBalanceMatchesLedgerAfterMixedMutations() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500, creditCardCurrency: "USD", creditCardLimit: 1000)
        let cashExpense = SyntheticData.transaction(helper: helper, wallet: wallet, amount: 25)
        SyntheticData.transaction(helper: helper, wallet: wallet, amount: 10, paymentMethod: .cc)
        SyntheticData.transaction(helper: helper, wallet: wallet, type: .income, category: "Top up", amount: 100)

        XCTAssertTrue(update(cashExpense, on: wallet, amount: 40))

        assertMoney(wallet.walletBaseBalance, 560)
        assertMoney(wallet.walletCashTotalExpense, 40)
        assertMoney(wallet.walletCashTotalIncome, 100)
        assertMoney(wallet.walletCreditCardExpense, 10)
    }

    func testCreateTransactionStillMaintainsTotals() {
        let wallet = SyntheticData.wallet(helper: helper, openingCash: 500)

        SyntheticData.transaction(helper: helper, wallet: wallet, amount: 10)
        SyntheticData.transaction(helper: helper, wallet: wallet, type: .income, category: "Top up", amount: 100)

        assertMoney(wallet.walletBaseBalance, 590)
        assertMoney(wallet.walletCashTotalExpense, 10)
        assertMoney(wallet.walletCashTotalIncome, 100)
    }
}
