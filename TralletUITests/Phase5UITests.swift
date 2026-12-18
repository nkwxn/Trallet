import XCTest

final class Phase5UITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-phase5-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.phase5.\(UUID().uuidString)"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
        UserDefaults(suiteName: defaultsSuite)?.removePersistentDomain(forName: defaultsSuite)
    }

    // MARK: - Helpers

    private func launch(seed: Bool, keepDefaults: Bool = false) {
        var arguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        if keepDefaults { arguments.append("-uitest-keep-defaults") }
        if seed { arguments.append("-uitest-seed-audit") }
        app.launchArguments = arguments
        app.launch()
    }

    private func relaunch() {
        app.terminate()
        launch(seed: false, keepDefaults: true)
    }

    private func openAuditWallet() {
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    private func createWallet(named name: String, amount: String) {
        let addButton = app.navigationBars["My Trip Wallets"].buttons["AddWalletButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))

        let nameField = app.textFields["WalletNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["WalletCashAmountField"]
        amountField.tap()
        amountField.typeText(amount)
        let currencyField = app.textFields["WalletCashCurrencyField"]
        currencyField.tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")
        nameField.tap()
        app.navigationBars["New Wallet"].buttons["Done"].tap()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 10))
    }

    private func openFilters() {
        let bookmark = app.buttons["filter"].firstMatch
        if !bookmark.waitForExistence(timeout: 3) {
            // iPadOS collapses the inline search field into a Search button.
            let searchButton = app.navigationBars.buttons.matching(
                NSPredicate(format: "label CONTAINS[c] 'search' OR identifier CONTAINS[c] 'search'")
            ).firstMatch
            if searchButton.exists, searchButton.isHittable {
                searchButton.tap()
            }
        }
        XCTAssertTrue(bookmark.waitForExistence(timeout: 10))
        bookmark.tap()
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5))
    }

    private func toggleFilter(_ label: String) {
        let toggle = app.switches[label].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Filter toggle missing: \(label)")
        if !toggle.isHittable { app.swipeUp() }
        let before = toggle.value as? String
        // SwiftUI exposes the whole row as the switch element; tap the trailing
        // switch control rather than the row label.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let after = toggle.value as? String
        XCTAssertNotEqual(before, after, "Filter toggle did not change: \(label)")
    }

    private func applyFilters() {
        let apply = app.navigationBars["Filters"].buttons["Apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    private func transactionRows() -> XCUIElementQuery {
        app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
    }

    private func waitForRowCount(_ expected: Int, timeout: TimeInterval = 5) {
        let deadline = Date().addingTimeInterval(timeout)
        while transactionRows().count != expected && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertEqual(transactionRows().count, expected)
    }

    // MARK: - Wallet management

    func testDuplicateNamedWalletsStayIndependentAndPersistAcrossRelaunch() {
        launch(seed: false)

        createWallet(named: "Twin Trip", amount: "100")
        createWallet(named: "Twin Trip", amount: "250")

        let cells = app.tables["WalletList"].cells.containing(.staticText, identifier: "Twin Trip")
        XCTAssertEqual(cells.count, 2, "Two wallets sharing a name must both be listed")
        XCTAssertTrue(app.tables["WalletList"].staticTexts["USD 100.00"].firstMatch.exists)
        XCTAssertTrue(app.tables["WalletList"].staticTexts["USD 250.00"].firstMatch.exists)

        relaunch()
        let relaunchedCells = app.tables["WalletList"].cells.containing(.staticText, identifier: "Twin Trip")
        XCTAssertTrue(relaunchedCells.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(relaunchedCells.count, 2, "Duplicate-named wallets must survive relaunch independently")
        XCTAssertTrue(app.tables["WalletList"].staticTexts["USD 100.00"].firstMatch.exists)
        XCTAssertTrue(app.tables["WalletList"].staticTexts["USD 250.00"].firstMatch.exists)
    }

    // MARK: - History filters

    func testCombinedFiltersApplyCancelResetAndEmptyResults() {
        launch(seed: true)
        openAuditWallet()

        XCTAssertEqual(transactionRows().count, 4)

        // Expense + Food + Cash narrows the wallet to the single cash food expense.
        openFilters()
        toggleFilter("Expenses")
        toggleFilter("Food")
        toggleFilter("Cash")
        applyFilters()

        waitForRowCount(1)
        XCTAssertTrue(transactionRows().containing(.staticText, identifier: "Food").firstMatch.exists)
        XCTAssertFalse(transactionRows().containing(.staticText, identifier: "Transport").firstMatch.exists)

        // Cancelling a draft preserves the applied filter.
        openFilters()
        toggleFilter("Transport")
        app.navigationBars["Filters"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        waitForRowCount(1)

        // Adding a date range outside the synthetic 2023 data yields an explicit empty state.
        openFilters()
        toggleFilter("Use date range")
        applyFilters()
        XCTAssertTrue(app.tables["TransactionHistory"].cells["NoTransactionResults"].firstMatch.waitForExistence(timeout: 5))

        // Reset clears filter dimensions and restores the full history.
        openFilters()
        let reset = app.buttons["Reset Filters"].firstMatch
        var scrolls = 0
        while (!reset.exists || !reset.isHittable) && scrolls < 6 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.tap()
        applyFilters()
        waitForRowCount(4)
    }

    // MARK: - Transaction validation and protection

    func testInvalidAmountKeepsDraftAndOpeningBalanceIsProtected() {
        launch(seed: true)
        openAuditWallet()

        let rowsBefore = transactionRows().count
        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))

        let categoryRow = app.tables.cells["TransactionCategoryRow"].firstMatch
        categoryRow.tap()
        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 5))
        app.tables.staticTexts["Food"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))

        let amountField = app.textFields["TransactionAmountField"].firstMatch
        XCTAssertTrue(amountField.waitForExistence(timeout: 5))
        amountField.tap()
        amountField.typeText("0")
        app.navigationBars["New Transaction"].buttons["SaveTransactionButton"].tap()

        let invalidAlert = app.alerts["Unable to save transaction"]
        XCTAssertTrue(invalidAlert.waitForExistence(timeout: 5))
        XCTAssertTrue(invalidAlert.staticTexts["Enter an amount greater than zero using the wallet currency."].exists)
        invalidAlert.buttons["Okay"].tap()

        // The form stays open with the draft so the user can correct it.
        XCTAssertTrue(app.navigationBars["New Transaction"].exists)
        XCTAssertEqual(amountField.value as? String, "0")

        app.navigationBars["New Transaction"].buttons["Cancel"].tap()
        let discardAlert = app.alerts["Discard changes?"]
        XCTAssertTrue(discardAlert.waitForExistence(timeout: 5))
        discardAlert.buttons["Discard"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        XCTAssertEqual(transactionRows().count, rowsBefore, "Invalid input must never create a transaction")

        // The opening balance entry is protected from deletion and editing.
        let openingRow = transactionRows().containing(.staticText, identifier: "Opening Balance").firstMatch
        XCTAssertTrue(openingRow.waitForExistence(timeout: 5))
        openingRow.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.toolbars.buttons["DeleteTransactionButton"].firstMatch.exists)
        app.navigationBars["View Transaction"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    // MARK: - Accessibility audit

    func testProfileAndWalletScreensPassAccessibilityAudit() throws {
        launch(seed: true)
        let profileTab = app.buttons["Profile"].firstMatch
        XCTAssertTrue(profileTab.waitForExistence(timeout: 10))
        profileTab.tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])

        app.buttons["Wallets"].firstMatch.tap()
        openAuditWallet()
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
    }

    // MARK: - Synthetic screenshots

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testCaptureSyntheticScreenshots() {
        launch(seed: true)
        openAuditWallet()
        attachScreenshot(named: "Phase5_WalletDetail")

        openFilters()
        attachScreenshot(named: "Phase5_Filters")
        let filtersNavBar = app.navigationBars["Filters"]
        let filtersGone = NSPredicate(format: "exists == false")
        filtersNavBar.buttons["Cancel"].tap()
        let tapDeadline = Date().addingTimeInterval(1.5)
        while filtersNavBar.exists && Date() < tapDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        if filtersNavBar.exists {
            // iPadOS form-sheet toolbar buttons can report an offset
            // accessibility frame; tap the visible top-leading button region.
            filtersNavBar.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        }
        expectation(for: filtersGone, evaluatedWith: app.navigationBars["Filters"])
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        let budgetCard = app.descendants(matching: .any).matching(identifier: "SetBudgetCard").firstMatch
        if budgetCard.waitForExistence(timeout: 5) {
            let hittableDeadline = Date().addingTimeInterval(5)
            while !budgetCard.isHittable && Date() < hittableDeadline {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            // At the largest accessibility text sizes the floating tab bar can
            // overlap the card's tap point; scroll it up before tapping.
            app.swipeUp()
            budgetCard.tap()
            let budgetNav = app.navigationBars["Trip Budget"]
            XCTAssertTrue(budgetNav.waitForExistence(timeout: 5))
            attachScreenshot(named: "Phase5_BudgetEditor")
            let cancelBudget = app.buttons["BudgetCancelButton"].firstMatch
            if cancelBudget.waitForExistence(timeout: 3) {
                cancelBudget.tap()
            } else {
                budgetNav.buttons["Cancel"].tap()
            }
            expectation(for: filtersGone, evaluatedWith: budgetNav)
            waitForExpectations(timeout: 5)
            XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        }

        app.navigationBars["Audit Trip"].buttons.element(boundBy: 0).tap()
        let profileTab = app.buttons["Profile"].firstMatch
        XCTAssertTrue(profileTab.waitForExistence(timeout: 5))
        profileTab.tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        attachScreenshot(named: "Phase5_Profile")

        let privacyRow = app.buttons["ProfilePrivacyRow"].firstMatch
        var swipes = 0
        while (!privacyRow.exists || !privacyRow.isHittable) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        if privacyRow.waitForExistence(timeout: 3) {
            privacyRow.tap()
            XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 5))
            attachScreenshot(named: "Phase5_Privacy")
        }
    }

    func testCaptureLandscapeWalletScreens() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(seed: true)
        let list = app.tables["WalletList"]
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        attachScreenshot(named: "Phase5_Landscape_WalletList")
        openAuditWallet()
        attachScreenshot(named: "Phase5_Landscape_WalletDetail")
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }
}
