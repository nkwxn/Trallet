import CoreData
import XCTest
@testable import Trallet

final class FoldableCompatibilityTests: XCTestCase {
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!
    private let usd = CurrencyMetadata(code: "USD")!
    private let day1 = Date(timeIntervalSince1970: 1_798_000_000)
    private let day2 = Date(timeIntervalSince1970: 1_798_086_400)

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

    private func money(_ minor: Int64) -> Money {
        Money(minorUnits: minor, currency: usd)
    }

    private func assertDuoSummary(
        cash: Int64,
        spend: Int64,
        budgetRemaining: Int64,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> WalletSnapshot {
        let snapshot = try XCTUnwrap(try repository.wallet(id: walletID))
        XCTAssertEqual(snapshot.summary.cashAvailable.minorUnits, cash, file: file, line: line)
        XCTAssertEqual(snapshot.summary.totalTripSpend.minorUnits, spend, file: file, line: line)
        XCTAssertEqual(snapshot.summary.budgetRemaining?.minorUnits, budgetRemaining, file: file, line: line)
        XCTAssertFalse(snapshot.summary.overBudget, file: file, line: line)
        return snapshot
    }

    private var walletID: UUID!

    func testDuoFixtureTotalsAndSingleUpdatePreserveAttachmentAndOpeningEntry() throws {
        let receipt = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x01])
        let wallet = try repository.createWallet(WalletDraft(
            name: "Duo Trip",
            currency: usd,
            openingBalance: money(50_000),
            thumbText: "DU",
            createdAt: day1
        ))
        walletID = wallet.id

        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .topUp,
            amount: money(10_000),
            category: "Top up",
            date: day1,
            paymentMethod: PaymentMethod.forKind(.topUp)
        ))
        let cash = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money(7_500),
            category: "Food",
            date: day1,
            paymentMethod: PaymentMethod.forKind(.cashExpense),
            notes: "Synthetic lunch",
            attachments: [AttachmentDraft(data: receipt, mimeType: "image/png", capturedAt: day1)],
            replacesAttachments: true
        ))
        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cardExpense,
            amount: money(5_000),
            category: "Transport",
            date: day2,
            paymentMethod: PaymentMethod.forKind(.cardExpense),
            notes: "Synthetic train"
        ))
        try repository.setBudget(id: wallet.id, budget: money(40_000))

        _ = try assertDuoSummary(cash: 52_500, spend: 12_500, budgetRemaining: 27_500)
        var entries = try repository.ledger(forWallet: wallet.id)
        XCTAssertEqual(entries.count, 4, "Four ledger records including opening")
        let opening = try XCTUnwrap(entries.first { $0.kind == .openingBalance })
        XCTAssertEqual(opening.amount.minorUnits, 50_000)
        let originalCash = try XCTUnwrap(entries.first { $0.id == cash.id })
        XCTAssertEqual(originalCash.attachmentIDs.count, 1)

        // Edit 75 -> 80 using the same single update path as the edit form.
        _ = try repository.updateTransaction(id: cash.id, draft: TransactionDraft(
            operationID: UUID(),
            walletID: wallet.id,
            kind: .cashExpense,
            amount: money(8_000),
            category: "Food",
            date: day1,
            paymentMethod: PaymentMethod.forKind(.cashExpense),
            notes: "Synthetic lunch",
            attachments: [AttachmentDraft(data: receipt, mimeType: "image/png", capturedAt: day1)],
            replacesAttachments: true
        ))

        _ = try assertDuoSummary(cash: 52_000, spend: 13_000, budgetRemaining: 27_000)
        entries = try repository.ledger(forWallet: wallet.id)
        XCTAssertEqual(entries.count, 4, "Update must not duplicate records")
        let updatedCash = try XCTUnwrap(entries.first { $0.id == cash.id })
        XCTAssertEqual(updatedCash.amount.minorUnits, 8_000)
        XCTAssertEqual(updatedCash.attachmentIDs.count, 1, "Receipt must survive the update")
        XCTAssertEqual(entries.filter { $0.kind == .openingBalance }.count, 1)
    }
}
