import CoreData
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
        notes: String? = nil
    ) -> Transaction {
        let countBefore = helper.transactionsArray.count
        helper.createTransaction(wallet, for: type, category: category, date: date, amount: amount, paymentMethod: paymentMethod, note: notes)
        guard helper.transactionsArray.count == countBefore + 1,
              let transaction = helper.transactionsArray.last else {
            fatalError("Transaction fixture creation failed")
        }
        return transaction
    }
}
