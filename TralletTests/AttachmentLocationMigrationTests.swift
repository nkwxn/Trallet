import CoreData
import MapKit
import UIKit
import XCTest
@testable import Trallet

final class AttachmentLocationMigrationTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private var storeURL: URL!
    private var controllers: [PersistentStoreController] = []

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("TralletMedia-\(UUID().uuidString).sqlite")
    }

    override func tearDown() {
        for controller in controllers {
            for store in controller.container.persistentStoreCoordinator.persistentStores {
                try? controller.container.persistentStoreCoordinator.remove(store)
            }
        }
        controllers = []
        for suffix in ["", "-wal", "-shm", ".backfill-v1", ".media-v1"] {
            try? FileManager.default.removeItem(atPath: storeURL.path + suffix)
        }
        storeURL = nil
        super.tearDown()
    }

    private func boot() -> StorageState {
        let controller = PersistentStoreController(storeURLOverride: storeURL)
        controllers.append(controller)
        return controller.bootstrap()
    }

    private func makeImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4))
        return renderer.image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    /// Writes legacy-only rows (no versioned fields) and returns once saved.
    private func seedLegacyRows(withImages: Bool, malformedPayload: Bool) throws {
        let container = TestStoreFactory.sqliteContainer(at: storeURL)
        let context = container.viewContext

        let wallet = NSEntityDescription.insertNewObject(forEntityName: "Wallet", into: context)
        wallet.setValue("Legacy Media", forKey: "walletName")
        wallet.setValue("USD", forKey: "walletBaseCurrency")
        wallet.setValue("LE", forKey: "walletThumb")
        wallet.setValue(UIColor.systemOrange, forKey: "walletThumbBG")
        wallet.setValue(SyntheticData.baseDate, forKey: "walletCreationDate")
        wallet.setValue(500.0, forKey: "walletBaseBalance")

        let opening = NSEntityDescription.insertNewObject(forEntityName: "Transaction", into: context)
        opening.setValue("Income", forKey: "transType")
        opening.setValue("Opening Balance", forKey: "transCategory")
        opening.setValue(500.0, forKey: "transAmount")
        opening.setValue(SyntheticData.baseDate, forKey: "transDateTime")
        opening.setValue(wallet, forKey: "parentWallet")

        let expense = NSEntityDescription.insertNewObject(forEntityName: "Transaction", into: context)
        expense.setValue("Expense", forKey: "transType")
        expense.setValue("Food", forKey: "transCategory")
        expense.setValue(25.0, forKey: "transAmount")
        expense.setValue(SyntheticData.baseDate, forKey: "transDateTime")
        expense.setValue("Cash", forKey: "transPaymentMethod")
        expense.setValue(wallet, forKey: "parentWallet")
        if withImages {
            expense.setValue([makeImage(), makeImage()] as NSObject, forKey: "transAttachments")
        }
        if malformedPayload {
            expense.setValue(Data([0x00, 0x01, 0x02]) as NSData, forKey: "transAttachments")
        }

        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: -37.8136, longitude: 144.9631))
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = "Synthetic Place"
        expense.setValue(mapItem, forKey: "transLocationItem")
        expense.setValue("Synthetic Place", forKey: "transLocationKeyword")

        try context.save()
        for store in container.persistentStoreCoordinator.persistentStores {
            try container.persistentStoreCoordinator.remove(store)
        }
    }

    private func legacyExpenses() throws -> [Transaction] {
        let context = controllers.last!.container.viewContext
        let request: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        request.predicate = NSPredicate(format: "transCategory == %@", "Food")
        return try context.fetch(request)
    }

    func testReceiptsMigrateIntoAttachmentsWithOrdering() throws {
        try seedLegacyRows(withImages: true, malformedPayload: false)
        XCTAssertEqual(boot(), .ready)

        let expenses = try legacyExpenses()
        let expense = try XCTUnwrap(expenses.first)
        let attachments = (expense.attachments as? Set<Attachment> ?? []).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(attachments.count, 2)
        XCTAssertEqual(attachments.map { $0.sortOrder }, [0, 1])
        for attachment in attachments {
            XCTAssertEqual(attachment.mimeType, "image/png")
            XCTAssertNotNil(attachment.content.flatMap(UIImage.init(data:)))
            XCTAssertNotNil(attachment.id)
        }
        // Legacy payload is preserved, not deleted.
        XCTAssertNotNil(expense.transAttachments)
    }

    func testLocationMigratesIntoPrimitiveFields() throws {
        try seedLegacyRows(withImages: false, malformedPayload: false)
        XCTAssertEqual(boot(), .ready)

        let expense = try XCTUnwrap(try legacyExpenses().first)
        XCTAssertEqual(expense.locationName, "Synthetic Place")
        XCTAssertEqual(expense.latitude, -37.8136, accuracy: 0.0001)
        XCTAssertEqual(expense.longitude, 144.9631, accuracy: 0.0001)
        XCTAssertEqual(expense.transLocationKeyword, "Synthetic Place")
        XCTAssertNotNil(expense.transLocationItem)
    }

    func testMediaMigrationIsIdempotentAcrossRelaunch() throws {
        try seedLegacyRows(withImages: true, malformedPayload: false)
        XCTAssertEqual(boot(), .ready)
        let firstCount = try legacyExpenses().first?.attachments?.count

        for store in controllers.last!.container.persistentStoreCoordinator.persistentStores {
            try controllers.last!.container.persistentStoreCoordinator.remove(store)
        }
        XCTAssertEqual(boot(), .ready)
        XCTAssertEqual(try legacyExpenses().first?.attachments?.count, firstCount)
        XCTAssertTrue(FileManager.default.fileExists(atPath: StoreMigrator.mediaMarkerURL(forStoreAt: storeURL).path))
    }

    func testUndecodableLegacyPayloadIsPreservedWithoutAttachmentRows() throws {
        try seedLegacyRows(withImages: false, malformedPayload: true)
        XCTAssertEqual(boot(), .ready)

        let expense = try XCTUnwrap(try legacyExpenses().first)
        XCTAssertTrue((expense.attachments?.count ?? 0) == 0)
        XCTAssertNotNil(expense.transAttachments)
    }

    func testDeletingTransactionCascadesAttachments() throws {
        try seedLegacyRows(withImages: true, malformedPayload: false)
        XCTAssertEqual(boot(), .ready)

        let container = controllers.last!.container
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let expense = try XCTUnwrap(try legacyExpenses().first)
        let transactionID = try XCTUnwrap(expense.id)

        XCTAssertEqual(try container.viewContext.count(for: Attachment.fetchRequest()), 2)
        try repository.deleteTransaction(id: transactionID, operationID: UUID())
        XCTAssertEqual(try container.viewContext.count(for: Attachment.fetchRequest()), 0)
    }

    func testRepositoryAttachmentRemovalAffectsOnlySelectedReceipt() throws {
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let wallet = try repository.createWallet(WalletDraft(name: "Media", currency: usd, openingBalance: Money.zero(usd)))
        let imageData = makeImage().pngData()!

        let draft = TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: Money(minorUnits: 2_500, currency: usd),
            category: "Food",
            date: SyntheticData.baseDate,
            attachments: [
                AttachmentDraft(data: imageData, mimeType: "image/png", capturedAt: nil),
                AttachmentDraft(data: imageData, mimeType: "image/png", capturedAt: nil),
                AttachmentDraft(data: imageData, mimeType: "image/png", capturedAt: nil)
            ],
            replacesAttachments: true
        )
        let created = try repository.createTransaction(draft)
        XCTAssertEqual(created.attachmentIDs.count, 3)

        let removedID = created.attachmentIDs[2]
        let updated = try repository.updateTransaction(
            id: created.id,
            draft: TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: Money(minorUnits: 2_500, currency: usd),
                category: "Food",
                date: SyntheticData.baseDate,
                attachments: Array(repeating: AttachmentDraft(data: imageData, mimeType: "image/png", capturedAt: nil), count: 2),
                replacesAttachments: true
            )
        )
        XCTAssertEqual(updated.attachmentIDs.count, 2)
        XCTAssertFalse(updated.attachmentIDs.contains(removedID))
        XCTAssertEqual(try container.viewContext.count(for: Attachment.fetchRequest()), 2)
    }
}
