import XCTest

final class LegacyFlowUITests: XCTestCase {
    private var storePath = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-audit-\(UUID().uuidString).sqlite"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
    }

    private func tapAlertButton(_ label: String, in alert: XCUIElement) {
        let button = alert.buttons[label]
        for _ in 0..<3 {
            if !alert.exists { return }
            button.tap()
            _ = alert.waitForExistence(timeout: 1)
        }
    }

    private func launch(seed: Bool) {
        var arguments = [
            "-uitest-store-path", storePath,
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        if seed {
            arguments.append("-uitest-seed-audit")
        }
        app.launchArguments = arguments
        app.launch()
    }

    private func openAuditWallet() {
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
    }

    private func startTransaction() {
        // The Add Transaction control is a floating button, not a nav item.
        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
    }

    private func openCategoryPicker() {
        let categoryRow = app.tables.cells["TransactionCategoryRow"].firstMatch
        XCTAssertTrue(categoryRow.waitForExistence(timeout: 5))
        categoryRow.tap()
        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 5))
    }

    private func selectCategory(_ label: String) {
        openCategoryPicker()
        let option = app.tables.staticTexts[label].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
    }

    private func enterAmount(_ amount: String) {
        let amountField = app.textFields["TransactionAmountField"].firstMatch
        XCTAssertTrue(amountField.waitForExistence(timeout: 10))
        amountField.tap()
        amountField.typeText(amount)
    }

    private func choosePaymentMethod(_ method: String) {
        let paymentRow = app.tables.cells["TransactionPaymentMethodRow"].firstMatch
        XCTAssertTrue(paymentRow.waitForExistence(timeout: 5))
        paymentRow.tap()
        let sheetButton = app.sheets.buttons[method].firstMatch
        if sheetButton.waitForExistence(timeout: 3) {
            sheetButton.tap()
        } else {
            app.buttons[method].firstMatch.tap()
        }
    }

    private func saveTransaction() {
        app.navigationBars["New Transaction"].buttons["Done"].tap()
    }

    private func assertBalance(_ expected: String) {
        let balance = app.staticTexts["WalletStatusBalance"].firstMatch
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        XCTAssertEqual(balance.label, expected)
    }

    func testEmptyStateAndTabNavigation() {
        launch(seed: false)

        let emptyTitle = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Traveling really soon")).firstMatch
        XCTAssertTrue(emptyTitle.waitForExistence(timeout: 10))

        app.buttons["Profile"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ProfileResetAllDataRow"].waitForExistence(timeout: 5))

        app.buttons["Wallets"].firstMatch.tap()
        XCTAssertTrue(emptyTitle.waitForExistence(timeout: 5))
    }

    func testDomesticWalletCreationAppearsInList() {
        launch(seed: true)

        let addButton = app.navigationBars["My Trip Wallets"].buttons["AddWalletButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))

        app.textFields["WalletNameField"].tap()
        app.textFields["WalletNameField"].typeText("Audit Wallet")
        app.textFields["WalletCashAmountField"].tap()
        app.textFields["WalletCashAmountField"].typeText("300")
        app.textFields["WalletCashCurrencyField"].tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")
        app.textFields["WalletNameField"].tap()
        app.navigationBars["New Wallet"].buttons["Done"].tap()

        let walletCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Wallet").firstMatch
        XCTAssertTrue(walletCell.waitForExistence(timeout: 10))
        XCTAssertTrue(walletCell.staticTexts["USD 300.00"].firstMatch.exists)
    }

    func testCreditCardWalletCreationShowsCardRow() {
        launch(seed: true)

        let addButton = app.navigationBars["My Trip Wallets"].buttons["AddWalletButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))

        app.textFields["WalletNameField"].tap()
        app.textFields["WalletNameField"].typeText("Card Wallet")
        app.textFields["WalletCashAmountField"].tap()
        app.textFields["WalletCashAmountField"].typeText("300")
        app.textFields["WalletCashCurrencyField"].tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")
        app.textFields["WalletNameField"].tap()

        let creditCardSwitch = app.switches["PlanCreditCardSwitch"].firstMatch
        XCTAssertTrue(creditCardSwitch.waitForExistence(timeout: 5))
        creditCardSwitch.tap()

        let limitField = app.textFields["WalletCCLimitField"].firstMatch
        XCTAssertTrue(limitField.waitForExistence(timeout: 5))
        if app.keyboards.firstMatch.exists {
            // The credit-card limit row can sit under the keyboard after the
            // switch reveals it; scroll it into the visible area first.
            app.swipeUp()
        }
        limitField.tap()
        limitField.typeText("1000")
        app.textFields["WalletCCCurrencyField"].tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")
        app.textFields["WalletNameField"].tap()
        app.navigationBars["New Wallet"].buttons["Done"].tap()

        let walletCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Card Wallet").firstMatch
        XCTAssertTrue(walletCell.waitForExistence(timeout: 10))
        walletCell.tap()

        XCTAssertTrue(app.staticTexts["Total Expense"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1,000.00"].firstMatch.waitForExistence(timeout: 5))
    }

    func testCashExpenseCreationUpdatesHistoryAndBalance() {
        launch(seed: true)
        openAuditWallet()

        startTransaction()
        selectCategory("Food")
        enterAmount("40")
        choosePaymentMethod("Cash")
        saveTransaction()

        XCTAssertTrue(app.tables["TransactionHistory"].cells["TransactionRow"].staticTexts["USD 40.00"].firstMatch.waitForExistence(timeout: 10))
        assertBalance("525.00")
        XCTAssertEqual(app.staticTexts["WalletStatusTotalExpense"].firstMatch.label, "USD 75.00")
    }

    func testCreditCardExpenseCreationAccumulatesCardExpense() {
        launch(seed: true)
        openAuditWallet()

        startTransaction()
        selectCategory("Transport")
        enterAmount("20")
        choosePaymentMethod("Credit Card")
        saveTransaction()

        assertBalance("565.00")
        XCTAssertTrue(app.staticTexts["Total Expense"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["20.00"].firstMatch.waitForExistence(timeout: 5))
    }

    func testIncomeCreationUpdatesBalanceAndIncomeTotal() {
        launch(seed: true)
        openAuditWallet()

        startTransaction()
        selectCategory("Top up")
        enterAmount("100")
        saveTransaction()

        assertBalance("665.00")
        XCTAssertEqual(app.staticTexts["WalletStatusTotalIncome"].firstMatch.label, "USD 200.00")
    }

    func testCustomCategoryAlertPresentsAndCancels() {
        launch(seed: true)
        openAuditWallet()

        startTransaction()
        openCategoryPicker()
        let others = app.tables.staticTexts["Others"].firstMatch
        XCTAssertTrue(others.waitForExistence(timeout: 5))
        var scrolls = 0
        while !others.isHittable && scrolls < 4 {
            app.swipeUp()
            scrolls += 1
        }
        others.tap()

        let alert = app.alerts["Enter Category"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.textFields.firstMatch.tap()
        alert.textFields.firstMatch.typeText("Souvenirs")
        tapAlertButton("Cancel", in: alert)
        XCTAssertFalse(alert.exists)

        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 5))
        app.navigationBars["Categories"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 10))
    }

    func testNotesPersistAndAppearInDetail() {
        launch(seed: true)
        openAuditWallet()

        startTransaction()
        selectCategory("Food")
        enterAmount("12")
        choosePaymentMethod("Cash")
        let notesField = app.textFields["TransactionNotesField"].firstMatch
        XCTAssertTrue(notesField.waitForExistence(timeout: 5))
        notesField.tap()
        notesField.typeText("Synthetic audit note")
        saveTransaction()

        let rows = app.tables["TransactionHistory"].cells
        let lastRow = rows.element(boundBy: rows.count - 1)
        XCTAssertTrue(lastRow.waitForExistence(timeout: 10))
        lastRow.tap()

        XCTAssertTrue(app.staticTexts["Synthetic audit note"].firstMatch.waitForExistence(timeout: 5))
    }

    func testHistoryGroupsTransactionsByDate() {
        launch(seed: true)
        openAuditWallet()

        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        formatter.locale = Locale(identifier: "en_US")
        let firstHeader = formatter.string(from: Date(timeIntervalSince1970: 1_700_000_000))
        let secondHeader = formatter.string(from: Date(timeIntervalSince1970: 1_700_086_400))

        XCTAssertTrue(app.tables["TransactionHistory"].staticTexts[firstHeader].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.tables["TransactionHistory"].staticTexts[secondHeader].firstMatch.waitForExistence(timeout: 5))
    }

    func testWalletDeletionRemovesWalletFromList() {
        launch(seed: true)

        let walletCell = app.tables["WalletList"].cells["WalletCell"].firstMatch
        XCTAssertTrue(walletCell.waitForExistence(timeout: 10))
        walletCell.swipeLeft()

        let deleteButton = app.buttons["Delete"].firstMatch
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
        deleteButton.tap()

        // Wallet deletion now requires explicit confirmation.
        let confirm = app.alerts.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()

        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Traveling really soon")).firstMatch.waitForExistence(timeout: 10))
    }

    func testTransactionDeletionFromHistoryWithConfirmation() {
        launch(seed: true)
        openAuditWallet()

        let rows = app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
        XCTAssertGreaterThan(rows.count, 0)
        let rowCountBefore = rows.count

        // History is newest-first, so the protected opening balance sits at the
        // top. Pick a deletable expense row explicitly.
        let targetRow = app.tables["TransactionHistory"].cells
            .matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Transport")
            .firstMatch
        XCTAssertTrue(targetRow.waitForExistence(timeout: 10))
        targetRow.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))

        let deleteButton = app.toolbars.buttons["DeleteTransactionButton"].firstMatch
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
        deleteButton.tap()

        let confirm = app.alerts.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()

        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        XCTAssertLessThan(app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow").count, rowCountBefore)
    }

    func testCreatedWalletSurvivesRelaunch() {
        launch(seed: true)

        let addButton = app.navigationBars["My Trip Wallets"].buttons["AddWalletButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))

        app.textFields["WalletNameField"].tap()
        app.textFields["WalletNameField"].typeText("Relaunch Wallet")
        app.textFields["WalletCashAmountField"].tap()
        app.textFields["WalletCashAmountField"].typeText("150")
        app.textFields["WalletCashCurrencyField"].tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")
        app.textFields["WalletNameField"].tap()
        app.navigationBars["New Wallet"].buttons["Done"].tap()

        let walletCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Relaunch Wallet").firstMatch
        XCTAssertTrue(walletCell.waitForExistence(timeout: 10))

        app.terminate()
        launch(seed: true)

        let relaunchedCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Relaunch Wallet").firstMatch
        XCTAssertTrue(relaunchedCell.waitForExistence(timeout: 10))
        XCTAssertTrue(relaunchedCell.staticTexts["USD 150.00"].firstMatch.exists)
    }

    func testUpdateWalletScreenShowsExistingNameAndThumbnail() {
        launch(seed: true)
        openAuditWallet()

        let editButton = app.navigationBars.buttons["EditWalletButton"].firstMatch
        XCTAssertTrue(editButton.waitForExistence(timeout: 5))
        editButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))

        let nameField = app.textFields["WalletNameField"].firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        XCTAssertEqual(nameField.value as? String, "Audit Trip")

        let thumbnailText = app.staticTexts["WalletThumbnailText"].firstMatch
        XCTAssertTrue(thumbnailText.waitForExistence(timeout: 5))
        XCTAssertEqual(thumbnailText.label, "AU")
    }

    func testUpdateWalletNameSavesInPlaceWithoutDuplicating() {
        launch(seed: true)
        openAuditWallet()

        let editButton = app.navigationBars.buttons["EditWalletButton"].firstMatch
        XCTAssertTrue(editButton.waitForExistence(timeout: 5))
        editButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))

        let nameField = app.textFields["WalletNameField"].firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        // Select the whole value first: a plain tap parks the caret in the
        // middle of the text and would garble delete/insert keystrokes.
        nameField.tap()
        nameField.press(forDuration: 1.1)
        let selectAll = app.menuItems["Select All"]
        if selectAll.waitForExistence(timeout: 3) {
            selectAll.tap()
        }
        nameField.typeText("Renamed Trip")
        XCTAssertEqual(nameField.value as? String, "Renamed Trip")

        app.navigationBars["New Wallet"].buttons["Done"].tap()

        // Wallet detail title refreshes through PreviousPageDelegate.reloadTable.
        XCTAssertTrue(app.navigationBars["Renamed Trip"].waitForExistence(timeout: 5))

        // Return to the wallet list (tab button when visible, else the back button).
        let walletsTab = app.buttons["Wallets"].firstMatch
        if walletsTab.exists {
            walletsTab.tap()
        } else {
            app.navigationBars["Renamed Trip"].buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 5))

        let renamedCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Renamed Trip").firstMatch
        XCTAssertTrue(renamedCell.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch.exists)
    }
}
