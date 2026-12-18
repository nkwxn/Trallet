import XCTest

/// Offline and denied-permission verification using the isolated DEBUG store.
/// The app has no network dependency; this test denies the location prompt
/// and confirms manual entry, saving and history still work.
final class PrivacyOfflineUITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-offline-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.offline.\(UUID().uuidString)"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
        UserDefaults(suiteName: defaultsSuite)?.removePersistentDomain(forName: defaultsSuite)
    }

    private func launch() {
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            "-uitest-seed-audit",
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        app.launch()
    }

    private func openAuditWallet() {
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    private func transactionRows() -> XCUIElementQuery {
        app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
    }

    private func denyLocationPromptIfPresent() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: 3) else { return }
        let denyPredicate = NSPredicate(format: "label CONTAINS[c] %@", "Don")
        let deny = alert.buttons.matching(denyPredicate).firstMatch
        XCTAssertTrue(deny.waitForExistence(timeout: 3), "Location prompt deny button not found")
        deny.tap()
    }

    func testDeniedLocationPermissionStillAllowsManualLocationAndExpenseSave() {
        launch()
        openAuditWallet()
        let initialRows = transactionRows().count

        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))

        app.tables.cells["TransactionCategoryRow"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 5))
        app.tables.staticTexts["Food"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))

        // Choose on Map requests location; deny it.
        app.tables.cells["TransactionLocationRow"].firstMatch.tap()
        let chooseOnMap = app.buttons["Choose on Map"].firstMatch
        XCTAssertTrue(chooseOnMap.waitForExistence(timeout: 5))
        chooseOnMap.tap()
        denyLocationPromptIfPresent()

        XCTAssertTrue(app.navigationBars["Select Location"].waitForExistence(timeout: 10))
        app.navigationBars["Select Location"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))

        // Manual location entry requires no permission.
        app.tables.cells["TransactionLocationRow"].firstMatch.tap()
        let enterManually = app.buttons["Enter Name Manually"].firstMatch
        XCTAssertTrue(enterManually.waitForExistence(timeout: 5))
        enterManually.tap()
        let locationAlert = app.alerts["Enter Location"].firstMatch
        XCTAssertTrue(locationAlert.waitForExistence(timeout: 5))
        let field = locationAlert.textFields["ManualLocationField"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Harbor Station")
        XCTAssertEqual(field.value as? String, "Harbor Station")
        locationAlert.staticTexts["Enter Location"].firstMatch.tap()
        locationAlert.buttons["Save"].tap()
        let alertGone = NSPredicate(format: "exists == false")
        expectation(for: alertGone, evaluatedWith: locationAlert)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        let locationRow = app.tables.cells["TransactionLocationRow"].firstMatch
        XCTAssertTrue(locationRow.waitForExistence(timeout: 5))
        XCTAssertTrue(
            locationRow.label.contains("Harbor Station") || app.staticTexts["Harbor Station"].exists,
            "Location row label: \(locationRow.label)"
        )

        let amountField = app.textFields["TransactionAmountField"].firstMatch
        amountField.tap()
        amountField.typeText("20")
        app.navigationBars["New Transaction"].buttons["SaveTransactionButton"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        let deadline = Date().addingTimeInterval(5)
        while transactionRows().count != initialRows + 1 && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertEqual(transactionRows().count, initialRows + 1)
        XCTAssertTrue(transactionRows().containing(.staticText, identifier: "Harbor Station").firstMatch.exists)
    }

    func testManualWalletAndBudgetFlowsWorkWithoutNetwork() {
        launch()
        // Ensure a wallet can be opened and budget edited with no network
        // services available in the test environment.
        openAuditWallet()
        let budgetCard = app.descendants(matching: .any).matching(identifier: "SetBudgetCard").firstMatch
        XCTAssertTrue(budgetCard.waitForExistence(timeout: 5))
        budgetCard.tap()
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        let field = app.textFields["BudgetAmountField"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("300")
        app.buttons["Save Budget"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "USD 300.00")).firstMatch.waitForExistence(timeout: 5))
    }
}
