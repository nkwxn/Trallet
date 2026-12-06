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
