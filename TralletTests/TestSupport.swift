import CoreData
import MapKit
import UIKit
import XCTest
@testable import Trallet

enum TestStoreFactory {
    private static let appModel: NSManagedObjectModel = {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
            fatalError("App delegate unavailable in hosted tests")
        }
        return appDelegate.persistentContainer.managedObjectModel
    }()

    static func inMemoryContainer() -> NSPersistentContainer {
        let container = NSPersistentContainer(name: "Trallet", managedObjectModel: appModel)
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in
            loadError = error
        }
        XCTAssertNil(loadError)
        return container
    }

    static func sqliteContainer(at url: URL) -> NSPersistentContainer {
        let container = NSPersistentContainer(name: "Trallet", managedObjectModel: appModel)
        let description = NSPersistentStoreDescription(url: url)
        description.type = NSSQLiteStoreType
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in
            loadError = error
        }
        XCTAssertNil(loadError)
        return container
    }
}

enum SyntheticData {
    static let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

    @discardableResult
    static func wallet(
        helper: CoreDataHelper,
        name: String = "Trip",
        currency: String = "USD",
        openingCash: Double = 500,
        creditCardCurrency: String? = nil,
        creditCardLimit: Double? = nil
    ) -> Wallet {
        helper.createNewWallet(
            thumbBackground: UIColor.systemOrange,
            thumbText: "TR",
            name: name,
            baseCurrency: currency,
            baseCash: openingCash,
            ccCurrency: creditCardCurrency,
            ccLimit: creditCardLimit
        )
        guard let wallet = helper.walletsArray.last else {
            fatalError("Wallet fixture creation failed")
        }
        return wallet
    }

    @discardableResult
    static func transaction(
        helper: CoreDataHelper,
        wallet: Wallet,
        type: TransactionType = .expense,
        category: String = "Food",
        date: Date = baseDate,
        amount: Double = 25,
        paymentMethod: WalletStatusType = .cash,
        location: MKMapItem? = nil,
        notes: String? = nil
    ) -> Transaction {
        let countBefore = helper.transactionsArray.count
        helper.createTransaction(wallet, for: type, category: category, date: date, amount: amount, paymentMethod: paymentMethod, location: location, note: notes)
        guard helper.transactionsArray.count == countBefore + 1,
              let transaction = helper.transactionsArray.last else {
            fatalError("Transaction fixture creation failed")
        }
        return transaction
    }
}

struct LegacyWalletFixture {
    let domesticWallet: Wallet
    let overseasWallet: Wallet
    let duplicateWalletA: Wallet
    let duplicateWalletB: Wallet
    let cashExpense: Transaction
    let creditCardExpense: Transaction
    let topUp: Transaction
    let customCategoryExpense: Transaction
    let notesExpense: Transaction
    let locationExpense: Transaction
    let missingDateExpense: Transaction
    let malformedMethodExpense: Transaction
    let malformedAttachmentExpense: Transaction

    @discardableResult
    static func load(into helper: CoreDataHelper) -> LegacyWalletFixture {
        let domestic = SyntheticData.wallet(
            helper: helper,
            name: "Domestic Trip",
            currency: "IDR",
            openingCash: 2_000_000,
            creditCardCurrency: "IDR",
            creditCardLimit: 5_000_000
        )
        let overseas = SyntheticData.wallet(
            helper: helper,
            name: "Overseas Trip",
            currency: "JPY",
            openingCash: 50_000,
            creditCardCurrency: "JPY",
            creditCardLimit: 100_000
        )
        let twinA = SyntheticData.wallet(helper: helper, name: "Twin Trip", currency: "USD", openingCash: 100)
        let twinB = SyntheticData.wallet(helper: helper, name: "Twin Trip", currency: "USD", openingCash: 100)

        let cashExpense = SyntheticData.transaction(helper: helper, wallet: domestic, date: SyntheticData.baseDate, amount: 25_000)
        let creditCardExpense = SyntheticData.transaction(helper: helper, wallet: domestic, date: SyntheticData.baseDate, amount: 100_000, paymentMethod: .cc)
        let topUp = SyntheticData.transaction(helper: helper, wallet: domestic, type: .income, category: "Top up", date: SyntheticData.baseDate.addingTimeInterval(86_400), amount: 500_000)
        let customCategory = SyntheticData.transaction(helper: helper, wallet: domestic, category: "Souvenirs", date: SyntheticData.baseDate, amount: 15_000)
        let notesExpense = SyntheticData.transaction(helper: helper, wallet: domestic, date: SyntheticData.baseDate, amount: 5_000, notes: "Synthetic note")
        let missingDate = SyntheticData.transaction(helper: helper, wallet: domestic, date: SyntheticData.baseDate, amount: 1_000)
        let malformedMethod = SyntheticData.transaction(helper: helper, wallet: domestic, date: SyntheticData.baseDate, amount: 2_000)
        let malformedAttachment = SyntheticData.transaction(helper: helper, wallet: domestic, date: SyntheticData.baseDate, amount: 3_000)

        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: -37.8136, longitude: 144.9631))
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = "Synthetic Place"
        let locationExpense = SyntheticData.transaction(helper: helper, wallet: overseas, date: SyntheticData.baseDate, amount: 3_000, location: mapItem)

        SyntheticData.transaction(helper: helper, wallet: twinA, date: SyntheticData.baseDate, amount: 10)
        SyntheticData.transaction(helper: helper, wallet: twinB, date: SyntheticData.baseDate, amount: 20)

        missingDate.setValue(nil, forKey: "transDateTime")
        malformedMethod.setValue(nil, forKey: "transPaymentMethod")
        malformedAttachment.setValue(Data([0x00, 0x01, 0x02]) as NSData, forKey: "transAttachments")
        helper.save()

        return LegacyWalletFixture(
            domesticWallet: domestic,
            overseasWallet: overseas,
            duplicateWalletA: twinA,
            duplicateWalletB: twinB,
            cashExpense: cashExpense,
            creditCardExpense: creditCardExpense,
            topUp: topUp,
            customCategoryExpense: customCategory,
            notesExpense: notesExpense,
            locationExpense: locationExpense,
            missingDateExpense: missingDate,
            malformedMethodExpense: malformedMethod,
            malformedAttachmentExpense: malformedAttachment
        )
    }
}

/// Builds genuine legacy (v1 model) SQLite stores using only legacy keys, so
/// migration tests exercise the real upgrade path. Never used against real data.
enum LegacyStoreBuilder {
    enum BuilderError: Error {
        case modelUnavailable
    }

    static let creationDate = SyntheticData.baseDate

    static func legacyModel() throws -> NSManagedObjectModel {
        guard let momd = Bundle(for: AppDelegate.self).url(forResource: "Trallet", withExtension: "momd") else {
            throw BuilderError.modelUnavailable
        }
        let momURL = momd.appendingPathComponent("Trallet.mom")
        guard let model = NSManagedObjectModel(contentsOf: momURL) else {
            throw BuilderError.modelUnavailable
        }
        return model
    }

    /// Creates a complete legacy store at `url` and returns the coordinator so
    /// the caller can keep the store alive or migrate it.
    @discardableResult
    static func makeLegacyStore(at url: URL) throws -> NSPersistentStoreCoordinator {
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: try legacyModel())
        try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: url, options: nil)

        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator

        let domestic = wallet(
            named: "Domestic Trip",
            currency: "IDR",
            opening: 2_000_000,
            creditCardCurrency: "IDR",
            creditCardLimit: 5_000_000,
            into: context
        )
        _ = transaction(into: context, wallet: domestic, type: "Income", category: "Opening Balance", amount: 2_000_000, date: creationDate, payment: nil)
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Food", amount: 25_000, date: creationDate, payment: "Cash")
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Food", amount: 100_000, date: creationDate, payment: "Credit Card")
        _ = transaction(into: context, wallet: domestic, type: "Income", category: "Top up", amount: 500_000, date: creationDate.addingTimeInterval(86_400), payment: nil)
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Souvenirs", amount: 15_000, date: creationDate, payment: "Cash")
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Food", amount: 5_000, date: creationDate, payment: "Cash", notes: "Synthetic note")
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Food", amount: 1_000, date: nil, payment: "Cash")
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Food", amount: 2_000, date: creationDate, payment: nil)
        _ = transaction(into: context, wallet: domestic, type: "Expense", category: "Food", amount: 3_000, date: creationDate, payment: "Cash", attachment: Data([0x00, 0x01, 0x02]))

        let overseas = wallet(
            named: "Overseas Trip",
            currency: "JPY",
            opening: 50_000,
            creditCardCurrency: "JPY",
            creditCardLimit: 100_000,
            into: context
        )
        _ = transaction(into: context, wallet: overseas, type: "Income", category: "Opening Balance", amount: 50_000, date: creationDate, payment: nil)
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: -37.8136, longitude: 144.9631))
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = "Synthetic Place"
        _ = transaction(into: context, wallet: overseas, type: "Expense", category: "Food", amount: 3_000, date: creationDate, payment: "Cash", location: mapItem, locationKeyword: "Synthetic Place")

        let twinA = wallet(named: "Twin Trip", currency: "USD", opening: 100, into: context)
        let twinB = wallet(named: "Twin Trip", currency: "USD", opening: 100, into: context)
        _ = transaction(into: context, wallet: twinA, type: "Income", category: "Opening Balance", amount: 100, date: creationDate, payment: nil)
        _ = transaction(into: context, wallet: twinA, type: "Expense", category: "Food", amount: 10, date: creationDate, payment: "Cash")
        _ = transaction(into: context, wallet: twinB, type: "Income", category: "Opening Balance", amount: 100, date: creationDate, payment: nil)
        _ = transaction(into: context, wallet: twinB, type: "Expense", category: "Food", amount: 20, date: creationDate, payment: "Cash")

        try context.save()
        return coordinator
    }

    private static func wallet(
        named name: String,
        currency: String,
        opening: Double,
        creditCardCurrency: String? = nil,
        creditCardLimit: Double = 0,
        into context: NSManagedObjectContext
    ) -> NSManagedObject {
        let wallet = NSEntityDescription.insertNewObject(forEntityName: "Wallet", into: context)
        wallet.setValue(name, forKey: "walletName")
        wallet.setValue(currency, forKey: "walletBaseCurrency")
        wallet.setValue(String(currency.prefix(2)), forKey: "walletThumb")
        wallet.setValue(UIColor.systemOrange, forKey: "walletThumbBG")
        wallet.setValue(creationDate, forKey: "walletCreationDate")
        wallet.setValue(opening, forKey: "walletBaseBalance")
        wallet.setValue(0.0, forKey: "walletCashTotalExpense")
        wallet.setValue(0.0, forKey: "walletCashTotalIncome")
        wallet.setValue(0.0, forKey: "conversionRate")
        if let creditCardCurrency = creditCardCurrency {
            wallet.setValue(creditCardCurrency, forKey: "walletCreditCardCurrency")
            wallet.setValue(creditCardLimit, forKey: "walletCreditCardLimit")
        }
        return wallet
    }

    @discardableResult
    private static func transaction(
        into context: NSManagedObjectContext,
        wallet: NSManagedObject,
        type: String,
        category: String,
        amount: Double,
        date: Date?,
        payment: String?,
        notes: String? = nil,
        attachment: Any? = nil,
        location: MKMapItem? = nil,
        locationKeyword: String? = nil
    ) -> NSManagedObject {
        let transaction = NSEntityDescription.insertNewObject(forEntityName: "Transaction", into: context)
        transaction.setValue(type, forKey: "transType")
        transaction.setValue(category, forKey: "transCategory")
        transaction.setValue(amount, forKey: "transAmount")
        transaction.setValue(date, forKey: "transDateTime")
        transaction.setValue(payment, forKey: "transPaymentMethod")
        transaction.setValue(notes, forKey: "transNotes")
        transaction.setValue(attachment, forKey: "transAttachments")
        transaction.setValue(location, forKey: "transLocationItem")
        transaction.setValue(locationKeyword, forKey: "transLocationKeyword")
        transaction.setValue(wallet, forKey: "parentWallet")
        return transaction
    }
}

