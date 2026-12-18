import XCTest

final class Phase3UITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-phase3-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.phase3.\(UUID().uuidString)"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
    }

    // MARK: - Helpers

    private func launch(seed: Bool = true, keepDefaults: Bool = false) {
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

    private func relaunch(seed: Bool = false) {
        app.terminate()
        launch(seed: seed, keepDefaults: true)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Archive/Restore moved into the wallet options menu (commit 91a4bb5).
    private func tapArchiveFromWalletMenu() {
        let options = app.navigationBars.buttons["WalletOptionsButton"].firstMatch
        XCTAssertTrue(options.waitForExistence(timeout: 5))
        options.tap()
        let archive = app.buttons["WalletArchiveButton"].firstMatch
        XCTAssertTrue(archive.waitForExistence(timeout: 5))
        archive.tap()
    }

    private func openProfile() {
        let tab = app.buttons["Profile"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
    }

    private func openAuditWallet() {
        let walletsTab = app.buttons["Wallets"].firstMatch
        if walletsTab.exists { walletsTab.tap() }
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    private func scrollToHittable(_ target: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while (!target.exists || !target.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(target.exists, "Element not found after scrolling")
    }

    private func waitForElementAfterScrolling(_ target: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while !target.exists && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(target.exists, "Element not found after scrolling")
    }

    private func tapWhenHittable(_ target: XCUIElement, maxSwipes: Int = 8) {
        scrollToHittable(target, maxSwipes: maxSwipes)
        target.tap()
    }

    private func waitForDisappearance(_ target: XCUIElement, timeout: TimeInterval = 5) {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: target)
        _ = XCTWaiter.wait(for: [expectation], timeout: timeout)
    }

    private func addScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func deleteCharacters(_ count: Int) -> String {
        String(repeating: XCUIKeyboardKey.delete.rawValue, count: count)
    }

    // MARK: - Profile

    func testProfileShowsLocalSettingsSections() {
        launch(seed: false)
        openProfile()

        XCTAssertTrue(app.staticTexts["Welcome to Trallet"].waitForExistence(timeout: 5))
        // The large navigation title must render visibly at rest (regression:
        // an opaque custom toolbar background hid the large-title label).
        let largeTitle = app.navigationBars["Profile"].staticTexts["Profile"].firstMatch
        XCTAssertTrue(largeTitle.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(largeTitle.frame.height, 28, "Expected the large navigation title, not the inline one")
        addScreenshot("ProfileAtTop")
        XCTAssertTrue(app.textFields["ProfileDisplayNameField"].exists)
        scrollToHittable(app.buttons["ProfileHomeCurrencyRow"])
        scrollToHittable(app.buttons["ProfileAppearanceRow"])
        scrollToHittable(app.buttons["ProfilePrivacyRow"])
        scrollToHittable(app.buttons["ProfileResetAllDataRow"])
        scrollToHittable(app.buttons["ProfileAboutRow"])

        addScreenshot("Profile")
    }

    func testDisplayNamePersistsAcrossRelaunch() {
        launch(seed: false)
        openProfile()

        let field = app.textFields["ProfileDisplayNameField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Nico")
        XCTAssertTrue(app.staticTexts["Welcome back, Nico"].waitForExistence(timeout: 5))

        relaunch()
        openProfile()
        XCTAssertTrue(app.staticTexts["Welcome back, Nico"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["ProfileDisplayNameField"].value as? String, "Nico")
    }

    func testHomeCurrencySelectionPersistsAndLeavesWalletsUnchanged() {
        launch(seed: true)
        openProfile()

        app.buttons["ProfileHomeCurrencyRow"].tap()
        XCTAssertTrue(app.navigationBars["Default Home Currency"].waitForExistence(timeout: 5))

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("IDR")
        let row = app.buttons["CurrencyRow_IDR"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ProfileHomeCurrencyRow"].label.contains("IDR"))

        relaunch()
        openProfile()
        XCTAssertTrue(app.buttons["ProfileHomeCurrencyRow"].label.contains("IDR"))

        openAuditWallet()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    func testAppearanceSelectionAppliesAndPersists() {
        launch(seed: false)
        openProfile()

        app.buttons["ProfileAppearanceRow"].tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5))
        app.buttons["AppearanceRow_dark"].tap()
        addScreenshot("AppearanceDark")

        app.navigationBars["Appearance"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ProfileAppearanceRow"].label.contains("Dark"))

        relaunch()
        openProfile()
        XCTAssertTrue(app.buttons["ProfileAppearanceRow"].label.contains("Dark"))

        app.buttons["ProfileAppearanceRow"].tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5))
        app.buttons["AppearanceRow_system"].tap()
        app.navigationBars["Appearance"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ProfileAppearanceRow"].label.contains("System"))
    }

    func testAboutAndPrivacyScreens() {
        launch(seed: false)
        openProfile()

        let privacyRow = app.buttons["ProfilePrivacyRow"]
        scrollToHittable(privacyRow)
        privacyRow.tap()
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 5))
        let storedText = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Stored on this device"))
            .firstMatch
        XCTAssertTrue(storedText.waitForExistence(timeout: 5))
        app.navigationBars["Privacy"].buttons.element(boundBy: 0).tap()

        let aboutRow = app.buttons["ProfileAboutRow"]
        scrollToHittable(aboutRow)
        aboutRow.tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        let version = element("AboutVersionLabel")
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        XCTAssertTrue(version.label.hasPrefix("Version "))
        XCTAssertFalse(version.label.contains("—"))
        addScreenshot("About")
    }

    // MARK: - Reset

    func testResetCancelPreservesDataAndConfirmResets() {
        launch(seed: true)
        openProfile()

        let resetRow = app.buttons["ProfileResetAllDataRow"]
        scrollToHittable(resetRow)
        resetRow.tap()

        let alert = app.alerts["Reset all Trallet data?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()
        waitForDisappearance(alert)

        // Cancelling changes nothing: the wallet is still there and opens normally.
        openAuditWallet()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        openProfile()
        let resetRowAgain = app.buttons["ProfileResetAllDataRow"]
        scrollToHittable(resetRowAgain)
        resetRowAgain.tap()

        let confirmAlert = app.alerts["Reset all Trallet data?"]
        XCTAssertTrue(confirmAlert.waitForExistence(timeout: 5))
        confirmAlert.buttons["Reset All Data"].tap()

        // Returns to the empty Wallets screen.
        let emptyTitle = app.staticTexts
            .containing(NSPredicate(format: "label CONTAINS %@", "Traveling really soon"))
            .firstMatch
        XCTAssertTrue(emptyTitle.waitForExistence(timeout: 10))
        XCTAssertFalse(app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch.exists)

        // A new wallet can be created immediately.
        let addButton = app.navigationBars["My Trip Wallets"].buttons["AddWalletButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))
        app.navigationBars["New Wallet"].buttons["Cancel"].tap()

        // Preferences return to defaults.
        openProfile()
        XCTAssertTrue(app.staticTexts["Welcome to Trallet"].waitForExistence(timeout: 5))
        addScreenshot("ProfileAfterReset")

        // The reset persists after relaunch.
        relaunch()
        let emptyAfterRelaunch = app.staticTexts
            .containing(NSPredicate(format: "label CONTAINS %@", "Traveling really soon"))
            .firstMatch
        XCTAssertTrue(emptyAfterRelaunch.waitForExistence(timeout: 10))
    }

    // MARK: - Budget

    func testBudgetCreateEditAndRemoveJourney() {
        launch(seed: true)
        openAuditWallet()

        let setCard = element("SetBudgetCard")
        XCTAssertTrue(setCard.waitForExistence(timeout: 10))
        tapWhenHittable(setCard)

        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        let field = app.textFields["BudgetAmountField"]
        tapWhenHittable(field)
        field.typeText("400")

        let preview = element("BudgetPreviewCard")
        waitForElementAfterScrolling(preview)
        XCTAssertTrue(preview.label.contains("Trip budget, 400.00 USD"), preview.label)
        XCTAssertTrue(preview.label.contains("Spent 35.00 USD"), preview.label)
        XCTAssertTrue(preview.label.contains("365.00 USD remaining"), preview.label)

        let save = app.buttons["BudgetSaveButton"]
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", "Save Budget")).count, 1)
        tapWhenHittable(save)
        waitForDisappearance(app.navigationBars["Trip Budget"])

        var card = element("BudgetProgressCard")
        waitForElementAfterScrolling(card)
        XCTAssertTrue(card.label.contains("Trip budget, 400.00 USD"), card.label)
        XCTAssertTrue(card.label.contains("9% used"), card.label)
        XCTAssertTrue(card.label.contains("365.00 USD remaining"), card.label)
        addScreenshot("BudgetWithinLimit")

        // Persists across relaunch.
        relaunch()
        openAuditWallet()
        card = element("BudgetProgressCard")
        waitForElementAfterScrolling(card)
        XCTAssertTrue(card.label.contains("Trip budget, 400.00 USD"), card.label)

        // Edit the existing budget.
        tapWhenHittable(card)
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        let editField = app.textFields["BudgetAmountField"]
        scrollToHittable(editField)
        XCTAssertEqual(editField.value as? String, "400.00")
        tapWhenHittable(editField)
        editField.typeText(deleteCharacters(6))
        editField.typeText("20")

        let editPreview = element("BudgetPreviewCard")
        waitForElementAfterScrolling(editPreview)
        XCTAssertTrue(editPreview.label.contains("175% used"), editPreview.label)
        XCTAssertTrue(editPreview.label.contains("15.00 USD over budget"), editPreview.label)
        let saveChanges = app.buttons["BudgetSaveButton"]
        scrollToHittable(saveChanges)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", "Save Changes")).count, 1)
        addScreenshot("BudgetSaveChanges")
        tapWhenHittable(saveChanges)
        waitForDisappearance(app.navigationBars["Trip Budget"])

        card = element("BudgetProgressCard")
        waitForElementAfterScrolling(card)
        XCTAssertTrue(card.label.contains("175% used"), card.label)
        XCTAssertTrue(card.label.contains("15.00 USD over budget"), card.label)
        addScreenshot("BudgetExceeded")

        // Remove the budget after confirming.
        tapWhenHittable(element("BudgetProgressCard"))
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        tapWhenHittable(app.buttons["BudgetRemoveButton"])
        let removeAlert = app.alerts["Remove this budget?"]
        XCTAssertTrue(removeAlert.waitForExistence(timeout: 5))
        removeAlert.buttons["Remove Budget"].tap()
        waitForDisappearance(app.navigationBars["Trip Budget"])

        XCTAssertTrue(element("SetBudgetCard").waitForExistence(timeout: 5))
        XCTAssertFalse(element("BudgetProgressCard").exists)

        relaunch()
        openAuditWallet()
        XCTAssertTrue(element("SetBudgetCard").waitForExistence(timeout: 10))
    }

    func testArchivedWalletBudgetIsReadOnly() {
        launch(seed: true)
        openAuditWallet()

        let setCard = element("SetBudgetCard")
        XCTAssertTrue(setCard.waitForExistence(timeout: 10))
        setCard.tap()
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        let field = app.textFields["BudgetAmountField"]
        tapWhenHittable(field)
        field.typeText("400")
        tapWhenHittable(app.buttons["BudgetSaveButton"])
        waitForDisappearance(app.navigationBars["Trip Budget"])

        tapArchiveFromWalletMenu()
        XCTAssertTrue(app.navigationBars["Audit Trip (Archived)"].waitForExistence(timeout: 5))

        let card = element("BudgetProgressCard")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(card.label.contains("Trip budget, 400.00 USD"), card.label)
        XCTAssertTrue(card.label.contains("Read-only"), card.label)

        // Archived wallets cannot open the editor.
        card.tap()
        XCTAssertFalse(app.navigationBars["Trip Budget"].waitForExistence(timeout: 2))

        // Restoring the wallet re-enables budget editing.
        tapArchiveFromWalletMenu()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        tapWhenHittable(element("BudgetProgressCard"))
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        scrollToHittable(app.buttons["BudgetRemoveButton"])
        XCTAssertTrue(app.buttons["BudgetRemoveButton"].exists)
        app.buttons["BudgetCancelButton"].tap()
        waitForDisappearance(app.navigationBars["Trip Budget"])
    }
}
