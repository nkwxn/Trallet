import XCTest

final class TransactionEditUITests: XCTestCase {
    private var storePath = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-ui-\(UUID().uuidString).sqlite"
        app = XCUIApplication()
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-seed",
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        app.launch()
    }

    override func tearDownWithError() throws {
        app.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
    }

    private func openSeededWallet() {
        let walletCell = app.tables["WalletList"].cells["WalletCell"].firstMatch
        XCTAssertTrue(walletCell.waitForExistence(timeout: 10))
        walletCell.tap()
    }

    private func openFirstTransaction() {
        // History is newest-first; the protected opening balance is first, so
        // open the seeded Food expense deliberately.
        let row = app.tables["TransactionHistory"].cells
            .matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Food")
            .firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
    }

    private func openEditScreen() {
        // Scope to the transaction detail bar; the wallet detail's pencil keeps
        // an "Edit" label in the hierarchy behind the modal.
        let editButton = app.navigationBars["View Transaction"].buttons["Edit"]
        XCTAssertTrue(editButton.waitForExistence(timeout: 5))
        editButton.tap()
        XCTAssertTrue(app.navigationBars["Update Transaction"].buttons["SaveTransactionButton"].waitForExistence(timeout: 5))
    }

    private func replaceAmount(with value: String) {
        let field = app.textFields["TransactionAmountField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        if let current = field.value as? String {
            for _ in 0..<current.count {
                field.typeText(XCUIKeyboardKey.delete.rawValue)
            }
        }
        field.typeText(value)
    }

    func testEditedAmountRefreshesDetailHistoryAndBalanceImmediately() {
        openSeededWallet()
        openFirstTransaction()
        XCTAssertTrue(app.staticTexts["USD 25.00"].waitForExistence(timeout: 5))

        openEditScreen()
        replaceAmount(with: "40")
        app.navigationBars["Update Transaction"].buttons["SaveTransactionButton"].tap()

        XCTAssertTrue(app.staticTexts["USD 40.00"].waitForExistence(timeout: 5))

        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(app.tables["TransactionHistory"].cells["TransactionRow"].staticTexts["USD 40.00"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["WalletStatusBalance"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["WalletStatusBalance"].label, "460.00")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.tables["WalletList"].cells["WalletCell"].staticTexts["USD 460.00"].waitForExistence(timeout: 5))
    }

    func testCancelledEditLeavesTransactionUnchanged() {
        openSeededWallet()
        openFirstTransaction()
        openEditScreen()

        replaceAmount(with: "99")
        app.navigationBars["Update Transaction"].buttons["Cancel"].tap()

        // A modified draft asks before discarding unsaved changes.
        let discard = app.alerts.buttons["Discard"]
        if discard.waitForExistence(timeout: 2) {
            discard.tap()
        }

        XCTAssertTrue(app.staticTexts["USD 25.00"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["USD 99.00"].exists)
    }

    func testEditedAmountPersistsAfterRelaunch() {
        openSeededWallet()
        openFirstTransaction()
        openEditScreen()
        replaceAmount(with: "40")
        app.navigationBars["Update Transaction"].buttons["SaveTransactionButton"].tap()
        XCTAssertTrue(app.staticTexts["USD 40.00"].waitForExistence(timeout: 5))

        app.terminate()
        app.launch()

        openSeededWallet()
        openFirstTransaction()
        XCTAssertTrue(app.staticTexts["USD 40.00"].waitForExistence(timeout: 5))
    }
}
