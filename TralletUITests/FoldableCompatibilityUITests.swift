import XCTest

final class FoldableCompatibilityUITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-duo-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.duo.\(UUID().uuidString)"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        XCUIDevice.shared.appearance = .light
        if XCUIDevice.shared.hinge != nil {
            XCUIDevice.shared.hinge?.angle = .pi
            XCUIDevice.shared.orientation = .portrait
        }
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
        UserDefaults(suiteName: defaultsSuite)?.removePersistentDomain(forName: defaultsSuite)
    }

    // MARK: - Helpers

    private func hinge() throws -> XCUIHinge {
        guard let hinge = XCUIDevice.shared.hinge else {
            throw XCTSkip("Requires an iPhone Duo simulator with a hinge")
        }
        return hinge
    }

    private func launchDuo(language: String = "en", locale: String = "en_US", accessibilityText: Bool = false) {
        var arguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            "-uitest-seed-duo",
            "-AppleLocale", locale,
            "-AppleLanguages", "(\(language))"
        ]
        if accessibilityText {
            arguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launchArguments = arguments
        app.launch()
    }

    private func waitUntil(timeout: TimeInterval = 8, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        var result = condition()
        while !result && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
            result = condition()
        }
        return result
    }

    private func isOnExpectedDisplay(outer: Bool) -> Bool {
        let width = app.windows.firstMatch.frame.width
        return outer ? (width > 0 && width < 550) : width >= 600
    }

    private func setHinge(_ axis: XCUIHinge, angle: CGFloat, outer: Bool) {
        axis.angle = angle
        let deadline = Date().addingTimeInterval(10)
        var reached = false
        while Date() < deadline {
            if isOnExpectedDisplay(outer: outer) {
                Thread.sleep(forTimeInterval: 0.6)
                if isOnExpectedDisplay(outer: outer) {
                    reached = true
                    break
                }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
        XCTAssertTrue(reached, "Display did not switch to \(outer ? "outer" : "inner")")
        Thread.sleep(forTimeInterval: 0.4)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func scrollToHittable(_ target: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while (!target.exists || !target.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(target.exists, "Element not found after scrolling: \(target)")
    }

    private func openWallet(named name: String) {
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: name).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 15), "Wallet cell missing: \(name)")
        cell.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 8), "Wallet detail did not open: \(name)")
    }

    private func openOptionsMenu() {
        let identified = app.buttons["WalletOptionsButton"].firstMatch
        if identified.waitForExistence(timeout: 3), identified.isHittable {
            identified.tap()
            return
        }
        let labeled = app.navigationBars.buttons["Wallet options"].firstMatch
        XCTAssertTrue(labeled.waitForExistence(timeout: 5), "Wallet options button not found")
        labeled.tap()
    }

    private func tapMenuAction(_ title: String) {
        let action = app.buttons[title].firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 5), "Menu action not found: \(title)")
        action.tap()
    }

    private func foodRow() -> XCUIElement {
        app.tables["TransactionHistory"].cells
            .matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Food")
            .firstMatch
    }

    private func transactionRows() -> XCUIElementQuery {
        app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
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

    private func openEditScreen() {
        let editButton = app.navigationBars["View Transaction"].buttons["Edit"]
        XCTAssertTrue(editButton.waitForExistence(timeout: 5))
        editButton.tap()
        XCTAssertTrue(app.navigationBars["Update Transaction"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["SaveTransactionButton"].waitForExistence(timeout: 5))
    }

    private func assertReceiptGridFits(file: StaticString = #filePath, line: UInt = #line) {
        let collection = app.collectionViews.firstMatch
        var swipes = 0
        while !collection.exists && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(collection.waitForExistence(timeout: 5), "Receipt collection missing", file: file, line: line)
        let cell = collection.cells.firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5), "Receipt thumbnail missing", file: file, line: line)
        let collectionFrame = collection.frame
        let cellFrame = cell.frame
        XCTAssertGreaterThan(cellFrame.width, 30, "Receipt tile collapsed", file: file, line: line)
        XCTAssertGreaterThanOrEqual(cellFrame.minX, collectionFrame.minX - 1, "Receipt tile clipped leading", file: file, line: line)
        XCTAssertLessThanOrEqual(cellFrame.maxX, collectionFrame.maxX + 1, "Receipt tile clipped trailing", file: file, line: line)
        XCTAssertLessThanOrEqual(cellFrame.maxY, collectionFrame.maxY + 1, "Receipt tile clipped vertically", file: file, line: line)
    }

    private func assertAddButtonInsideWindow(file: StaticString = #filePath, line: UInt = #line) {
        let button = element("AddTransactionButton")
        XCTAssertTrue(button.waitForExistence(timeout: 5), file: file, line: line)
        let frame = button.frame
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(frame.minX, window.minX - 1, "Add button outside leading edge", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxX, window.maxX + 1, "Add button outside trailing edge", file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.minY, window.minY - 1, "Add button above window", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxY, window.maxY + 1, "Add button below window", file: file, line: line)
        XCTAssertTrue(button.isHittable, "Add button not hittable", file: file, line: line)
    }

    private func dismissSharePresentation(app: XCUIApplication, dismissRegion: XCUIElement, activityList: XCUIElement, activityContent: XCUIElement) {
        if dismissRegion.exists {
            dismissRegion.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.1)).tap()
            return
        }
        let close = app.buttons["Close"].firstMatch
        if close.waitForExistence(timeout: 2) {
            close.tap()
        } else if activityList.exists {
            activityList.swipeDown()
        } else if activityContent.exists {
            activityContent.swipeDown()
        }
    }

    private func assertWalletDetailValues(balance: String, expense: String, budgetLeft: String, file: StaticString = #filePath, line: UInt = #line) {
        let balanceLabel = app.staticTexts["WalletStatusBalance"].firstMatch
        var downSwipes = 0
        while !balanceLabel.exists && downSwipes < 4 {
            app.swipeDown()
            downSwipes += 1
        }
        XCTAssertTrue(balanceLabel.waitForExistence(timeout: 8), file: file, line: line)
        XCTAssertEqual(balanceLabel.label, balance, file: file, line: line)
        let expenseLabel = app.staticTexts["WalletStatusTotalExpense"].firstMatch
        XCTAssertTrue(expenseLabel.exists, file: file, line: line)
        XCTAssertTrue(expenseLabel.label.contains(expense), "Expected total expense \(expense), got \(expenseLabel.label)", file: file, line: line)
        let budget = element("BudgetProgressCard")
        if !budget.waitForExistence(timeout: 2) {
            scrollToHittable(budget)
        }
        XCTAssertTrue(budget.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(budget.label.contains(budgetLeft), "Expected budget left \(budgetLeft), got \(budget.label)", file: file, line: line)
    }

    // MARK: - T5.6b Poses, displays and rotations

    func testHingePosesDisplaysAndRotationsKeepLayoutUsable() throws {
        let axis = try hinge()
        XCUIDevice.shared.appearance = .light
        launchDuo()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 15))

        setHinge(axis, angle: 0, outer: true)
        let outerFrame = app.windows.firstMatch.frame
        XCTAssertLessThan(outerFrame.width, outerFrame.height)
        openWallet(named: "Duo Trip")
        assertAddButtonInsideWindow()

        for angle in [0.6, 1.2, 2.2] as [CGFloat] {
            axis.angle = angle
            Thread.sleep(forTimeInterval: 1.0)
            XCTAssertTrue(app.navigationBars["Duo Trip"].exists, "Wallet detail lost at outer angle \(angle)")
            XCTAssertTrue(app.staticTexts["WalletStatusBalance"].exists)
        }

        setHinge(axis, angle: .pi, outer: false)
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8), "Folding open reset navigation")
        XCTAssertEqual(app.staticTexts["WalletStatusBalance"].firstMatch.label, "525.00")
        assertAddButtonInsideWindow()

        for angle in [2.2, 1.6, 0.8] as [CGFloat] {
            axis.angle = angle
            Thread.sleep(forTimeInterval: 1.0)
            XCTAssertTrue(app.navigationBars["Duo Trip"].exists, "Wallet detail lost at inner angle \(angle)")
            XCTAssertTrue(app.staticTexts["WalletStatusBalance"].exists)
            assertAddButtonInsideWindow()
        }

        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight, .portrait] {
            XCUIDevice.shared.orientation = orientation
            Thread.sleep(forTimeInterval: 1.0)
            let frame = app.windows.firstMatch.frame
            XCTAssertGreaterThan(frame.width, 0)
            XCTAssertGreaterThan(frame.height, 0)
            XCTAssertTrue(app.navigationBars["Duo Trip"].exists, "Wallet detail lost after rotation \(orientation.rawValue)")
            assertAddButtonInsideWindow()
        }

        setHinge(axis, angle: 0, outer: true)
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8), "Folding closed reset navigation")
        XCTAssertEqual(app.staticTexts["WalletStatusBalance"].firstMatch.label, "525.00")
        assertAddButtonInsideWindow()

        setHinge(axis, angle: .pi, outer: false)
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
        assertWalletDetailValues(balance: "525.00", expense: "75.00", budgetLeft: "275.00")
    }

    // MARK: - T5.6c Ledger continuity across folds

    func testEditAcrossFoldPreservesDraftReceiptTotalsSaveCancelAndRelaunch() throws {
        let axis = try hinge()
        XCUIDevice.shared.appearance = .light
        launchDuo()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 15))
        setHinge(axis, angle: .pi, outer: false)
        openWallet(named: "Duo Trip")
        assertWalletDetailValues(balance: "525.00", expense: "75.00", budgetLeft: "275.00")

        let row = foodRow()
        scrollToHittable(row)
        row.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["USD 75.00"].firstMatch.waitForExistence(timeout: 5))
        assertReceiptGridFits()

        openEditScreen()
        replaceAmount(with: "80")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Keyboard did not appear for amount editing")

        setHinge(axis, angle: 0, outer: true)
        let field = app.textFields["TransactionAmountField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Edit form lost after folding closed")
        XCTAssertEqual(field.value as? String, "80", "Amount draft lost after folding closed")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Keyboard focus lost after folding closed")
        XCTAssertTrue(app.navigationBars["Update Transaction"].exists, "Update navigation lost after folding closed")

        setHinge(axis, angle: .pi, outer: false)
        XCTAssertEqual(field.value as? String, "80", "Amount draft lost after unfolding")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Keyboard focus lost after unfolding")
        assertReceiptGridFits()

        app.buttons["SaveTransactionButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["USD 80.00"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        XCTAssertFalse(app.navigationBars["Update Transaction"].exists, "Save presented twice")

        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
        assertWalletDetailValues(balance: "520.00", expense: "80.00", budgetLeft: "270.00")

        XCTAssertTrue(waitUntil(timeout: 5) { self.transactionRows().count == 4 }, "Expected four ledger records including opening, got \(transactionRows().count)")
        let updatedFood = transactionRows().containing(.staticText, identifier: "USD 80.00").firstMatch
        XCTAssertTrue(updatedFood.waitForExistence(timeout: 5), "History did not update to USD 80.00")

        app.navigationBars["Duo Trip"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.tables["WalletList"].cells["WalletCell"].staticTexts["USD 520.00"].waitForExistence(timeout: 5))
        openWallet(named: "Duo Trip")

        openOptionsMenu()
        tapMenuAction("Insights")
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 8))
        let total = element("InsightsTotalExpenses")
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertTrue(total.label.contains("130.00"), "Insights total not updated: \(total.label)")
        let cash = element("InsightsCashAmount")
        XCTAssertTrue(cash.label.contains("80.00"), "Insights cash not updated: \(cash.label)")
        let card = element("InsightsCardAmount")
        XCTAssertTrue(card.label.contains("50.00"), "Insights card changed: \(card.label)")
        app.navigationBars["Insights"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))

        setHinge(axis, angle: 0, outer: true)
        let row80 = foodRow()
        scrollToHittable(row80)
        row80.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["USD 80.00"].firstMatch.waitForExistence(timeout: 5))
        openEditScreen()
        replaceAmount(with: "90")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        setHinge(axis, angle: .pi, outer: false)
        setHinge(axis, angle: 0, outer: true)
        XCTAssertEqual(app.textFields["TransactionAmountField"].value as? String, "90", "Reverse-fold draft lost")
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        let discard = app.alerts.buttons["Discard"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["USD 80.00"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["USD 90.00"].exists)
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
        assertWalletDetailValues(balance: "520.00", expense: "80.00", budgetLeft: "270.00")

        app.terminate()
        launchDuo()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 15))
        openWallet(named: "Duo Trip")
        assertWalletDetailValues(balance: "520.00", expense: "80.00", budgetLeft: "270.00")
        XCTAssertTrue(waitUntil(timeout: 5) { self.transactionRows().count == 4 })
        let persisted = foodRow()
        scrollToHittable(persisted)
        persisted.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["USD 80.00"].firstMatch.waitForExistence(timeout: 5))
        assertReceiptGridFits()
    }

    // MARK: - T5.6c Drafts, selection, search, filters, sorting, scrolling

    func testDraftsSelectionSearchFiltersSortingAndScrollSurviveResizing() throws {
        let axis = try hinge()
        XCUIDevice.shared.appearance = .light
        launchDuo()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 15))
        setHinge(axis, angle: .pi, outer: false)
        openWallet(named: "Duo Trip")

        // New transaction draft
        let add = element("AddTransactionButton")
        scrollToHittable(add)
        add.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 8))
        app.tables.cells["TransactionCategoryRow"].tap()
        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 5))
        app.tables.staticTexts["Food"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))

        // Popover-anchored pickers must present on the inner display's regular width.
        app.tables.cells["TransactionPaymentMethodRow"].tap()
        let creditCard = app.buttons["Credit Card"].firstMatch
        XCTAssertTrue(creditCard.waitForExistence(timeout: 5), "Payment method popover missing on inner display")
        creditCard.tap()
        XCTAssertTrue(app.tables.cells["TransactionPaymentMethodRow"].staticTexts["Credit Card"].waitForExistence(timeout: 5))
        app.tables.cells["TransactionLocationRow"].tap()
        let cancelLocation = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancelLocation.waitForExistence(timeout: 5), "Location popover missing on inner display")
        cancelLocation.tap()

        let amount = app.textFields["TransactionAmountField"]
        amount.tap()
        amount.typeText("25")
        setHinge(axis, angle: 0, outer: true)
        XCTAssertEqual(amount.value as? String, "25", "New transaction draft lost when folding closed")
        XCTAssertTrue(app.tables.staticTexts["Food"].firstMatch.exists, "Category selection lost when folding closed")
        setHinge(axis, angle: .pi, outer: false)
        XCTAssertEqual(amount.value as? String, "25")
        app.navigationBars["New Transaction"].buttons["Cancel"].tap()
        if app.alerts.buttons["Discard"].waitForExistence(timeout: 2) {
            app.alerts.buttons["Discard"].tap()
        }
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))

        // Budget draft
        let budgetCard = element("BudgetProgressCard")
        scrollToHittable(budgetCard)
        budgetCard.tap()
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 8))
        let budgetField = app.textFields["BudgetAmountField"]
        XCTAssertTrue(budgetField.waitForExistence(timeout: 5))
        budgetField.tap()
        if let current = budgetField.value as? String {
            for _ in 0..<current.count {
                budgetField.typeText(XCUIKeyboardKey.delete.rawValue)
            }
        }
        budgetField.typeText("450")
        setHinge(axis, angle: 0, outer: true)
        XCTAssertEqual(budgetField.value as? String, "450", "Budget draft lost when folding closed")
        XCTAssertTrue(element("BudgetPreviewCard").exists, "Budget preview unavailable after fold")
        setHinge(axis, angle: .pi, outer: false)
        XCTAssertEqual(budgetField.value as? String, "450")
        app.buttons["BudgetCancelButton"].firstMatch.tap()
        if app.alerts.buttons["Discard Changes"].waitForExistence(timeout: 2) {
            app.alerts.buttons["Discard Changes"].tap()
        }
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
        XCTAssertTrue(element("BudgetProgressCard").label.contains("400.00"), "Cancelled budget draft changed budget")
        XCTAssertTrue(element("BudgetProgressCard").label.contains("275.00"), "Cancelled budget draft changed remaining")

        // Search query survives folding
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 8))
        searchField.tap()
        searchField.typeText("Food")
        let searchedFood = foodRow()
        XCTAssertTrue(searchedFood.waitForExistence(timeout: 5))
        setHinge(axis, angle: 0, outer: true)
        XCTAssertEqual(app.searchFields.firstMatch.value as? String, "Food", "Search text lost when folding closed")
        XCTAssertTrue(foodRow().waitForExistence(timeout: 5), "Search results lost when folding closed")
        setHinge(axis, angle: .pi, outer: false)
        XCTAssertEqual(app.searchFields.firstMatch.value as? String, "Food", "Search text lost when unfolding")
        let cancelSearch = app.buttons["Cancel"].firstMatch
        if cancelSearch.waitForExistence(timeout: 3) {
            cancelSearch.tap()
        } else {
            let activeSearch = app.searchFields.firstMatch
            activeSearch.tap()
            let clearText = app.buttons["Clear text"].firstMatch
            if clearText.waitForExistence(timeout: 3) {
                clearText.tap()
            }
        }
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 5))

        // Filter selection survives folding
        let filter = app.buttons["filter"].firstMatch
        if !filter.waitForExistence(timeout: 3) {
            app.navigationBars["Duo Trip"].buttons.matching(NSPredicate(format: "label CONTAINS[c] 'search'")).firstMatch.tap()
        }
        XCTAssertTrue(filter.waitForExistence(timeout: 8))
        filter.tap()
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5))
        let cashToggle = app.switches["Cash"].firstMatch
        XCTAssertTrue(cashToggle.waitForExistence(timeout: 5))
        let before = cashToggle.value as? String
        cashToggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertNotEqual(cashToggle.value as? String, before)
        setHinge(axis, angle: 0, outer: true)
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5), "Filter sheet dismissed by fold")
        setHinge(axis, angle: .pi, outer: false)
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5))
        setHinge(axis, angle: 0, outer: true)
        app.navigationBars["Filters"].buttons["Apply"].tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 5))
        XCTAssertTrue(foodRow().waitForExistence(timeout: 5), "Applied cash filter lost Food transaction")
        setHinge(axis, angle: .pi, outer: false)

        // Sorting and scroll position survive folding
        let sortButton = app.buttons["SortTransactionsButton"].firstMatch
        var downSwipes = 0
        while (!sortButton.exists || !sortButton.isHittable) && downSwipes < 8 {
            app.swipeDown()
            downSwipes += 1
        }
        XCTAssertTrue(sortButton.waitForExistence(timeout: 5))
        sortButton.tap()
        tapMenuAction("Oldest first")
        XCTAssertTrue(transactionRows().firstMatch.waitForExistence(timeout: 5))
        setHinge(axis, angle: 0, outer: true)
        XCTAssertTrue(app.tables["TransactionHistory"].exists)
        let persistedRow = foodRow()
        scrollToHittable(persistedRow)
        setHinge(axis, angle: .pi, outer: false)
        XCTAssertTrue(foodRow().exists, "Scroll position reset by unfolding")
        setHinge(axis, angle: 0, outer: true)
        XCTAssertTrue(app.tables["TransactionHistory"].exists)
    }

    // MARK: - T5.6d Options, receipt grid, export and Profile

    func testWalletOptionsArchiveRestoreReceiptGridExportAndProfileAcrossDisplays() throws {
        let axis = try hinge()
        XCUIDevice.shared.appearance = .light
        launchDuo()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 15))
        setHinge(axis, angle: .pi, outer: false)
        openWallet(named: "Duo Trip")

        // Receipt grid adapts on both displays in detail and edit.
        let row = foodRow()
        scrollToHittable(row)
        row.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 8))
        assertReceiptGridFits()
        let innerTile = app.collectionViews.firstMatch.cells.firstMatch.frame.width
        setHinge(axis, angle: 0, outer: true)
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))
        assertReceiptGridFits()
        let outerTile = app.collectionViews.firstMatch.cells.firstMatch.frame.width
        XCTAssertNotEqual(innerTile, outerTile, "Receipt grid did not adapt to display width")
        openEditScreen()
        assertReceiptGridFits()
        setHinge(axis, angle: .pi, outer: false)
        assertReceiptGridFits()
        app.navigationBars["Update Transaction"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))

        // Options menu actions on inner and outer.
        openOptionsMenu()
        XCTAssertTrue(app.buttons["Insights"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Export CSV"].firstMatch.exists)
        XCTAssertTrue(app.buttons["Archive wallet"].firstMatch.exists)
        app.buttons["Archive wallet"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Duo Trip (Archived)"].waitForExistence(timeout: 8))
        setHinge(axis, angle: 0, outer: true)
        XCTAssertTrue(app.navigationBars["Duo Trip (Archived)"].waitForExistence(timeout: 5))
        openOptionsMenu()
        XCTAssertTrue(app.buttons["Restore wallet"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Restore wallet"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
        setHinge(axis, angle: .pi, outer: false)
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 5))

        // Export cancellation and share sheet cancellation on both displays.
        openOptionsMenu()
        tapMenuAction("Export CSV")
        let alert = app.alerts["Export CSV?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 5))

        openOptionsMenu()
        tapMenuAction("Export CSV")
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Export CSV"].tap()
        let activityList = app.otherElements["ActivityListView"].firstMatch
        let activityContent = app.otherElements["ActivityContentView"].firstMatch
        let dismissRegion = app.otherElements["PopoverDismissRegion"].firstMatch
        let shareAppeared = activityList.waitForExistence(timeout: 15) || activityContent.waitForExistence(timeout: 5)
        XCTAssertTrue(shareAppeared, "Share sheet did not appear on inner display")
        dismissSharePresentation(app: app, dismissRegion: dismissRegion, activityList: activityList, activityContent: activityContent)
        XCTAssertTrue(waitUntil(timeout: 10) { !activityList.exists && !activityContent.exists && !dismissRegion.exists }, "Share sheet did not dismiss on inner display")
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 10))

        setHinge(axis, angle: 0, outer: true)
        openOptionsMenu()
        tapMenuAction("Export CSV")
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Export CSV"].tap()
        let outerShare = activityList.waitForExistence(timeout: 15) || activityContent.waitForExistence(timeout: 5)
        XCTAssertTrue(outerShare, "Share sheet did not appear on outer display")
        let popover = app.popovers.firstMatch
        if popover.exists {
            XCTAssertTrue(popover.frame.intersects(app.windows.firstMatch.frame), "Share popover is offscreen")
        }
        dismissSharePresentation(app: app, dismissRegion: dismissRegion, activityList: activityList, activityContent: activityContent)
        XCTAssertTrue(waitUntil(timeout: 10) { !activityList.exists && !activityContent.exists && !dismissRegion.exists }, "Share sheet did not dismiss on outer display")
        XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 10))

        // Profile final row and 44 pt targets on both displays.
        let profileTab = app.buttons["Profile"].firstMatch
        XCTAssertTrue(profileTab.waitForExistence(timeout: 5))
        if profileTab.isHittable {
            profileTab.tap()
        } else {
            profileTab.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 8))
        let about = app.buttons["ProfileAboutRow"]
        scrollToHittable(about, maxSwipes: 10)
        XCTAssertGreaterThanOrEqual(about.frame.height, 43.5)
        XCTAssertGreaterThanOrEqual(about.frame.width, 43.5)
        setHinge(axis, angle: .pi, outer: false)
        scrollToHittable(app.buttons["ProfileAboutRow"], maxSwipes: 10)
        XCTAssertTrue(app.buttons["ProfileAboutRow"].exists)
        let options = app.buttons["ProfileAppearanceRow"]
        if options.exists {
            XCTAssertGreaterThanOrEqual(options.frame.height, 43.5)
        }
    }

    // MARK: - T5.6d M5-7 retest at largest Dynamic Type on the narrow outer display

    func testLargestAccessibilityTextWalletSummaryOnOuterDisplay() throws {
        let axis = try hinge()
        XCUIDevice.shared.appearance = .light
        launchDuo(accessibilityText: true)
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 20))
        setHinge(axis, angle: 0, outer: true)
        openWallet(named: "Duo Trip")
        let balance = app.staticTexts["WalletStatusBalance"].firstMatch
        XCTAssertTrue(balance.waitForExistence(timeout: 8))
        XCTAssertTrue(balance.label.contains("525.00"), "Balance label clipped: \(balance.label)")
        XCTAssertFalse(balance.label.contains("…"))
        XCTAssertFalse(balance.label.contains("..."))
        XCTAssertTrue(app.staticTexts["WalletStatusTotalIncome"].firstMatch.label.contains("100.00"))
        XCTAssertTrue(app.staticTexts["WalletStatusTotalExpense"].firstMatch.label.contains("75.00"))
        assertAddButtonInsideWindow()
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "Duo_outer_M5_7_AX_XXXL"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - T5.6d/f Accessibility audits on both displays

    func testAccessibilityAuditOnOuterAndInnerDisplays() throws {
        let axis = try hinge()
        XCUIDevice.shared.appearance = .light
        launchDuo()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 15))
        setHinge(axis, angle: 0, outer: true)
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])

        openWallet(named: "Duo Trip")
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
        XCTAssertEqual(app.staticTexts["WalletStatusBalance"].firstMatch.label, "525.00")

        setHinge(axis, angle: .pi, outer: false)
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
        openOptionsMenu()
        tapMenuAction("Insights")
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 8))
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
    }

    // MARK: - T5.6e Native screenshot candidates

    func testCaptureCandidatesForT5_6e() throws {
        guard ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1" else {
            throw XCTSkip("Driven by Scripts/capture_duo_screenshots.sh")
        }
        let axis = try hinge()
        let configurations: [(id: String, language: String, locale: String, outer: Bool)] = [
            ("outer_en", "en", "en_US", true),
            ("outer_id", "id", "id_ID", true),
            ("inner_en", "en", "en_US", false),
            ("inner_id", "id", "id_ID", false)
        ]
        for configuration in configurations {
            app.terminate()
            for suffix in ["", "-wal", "-shm"] {
                try? FileManager.default.removeItem(atPath: storePath + suffix)
            }
            UserDefaults(suiteName: defaultsSuite)?.removePersistentDomain(forName: defaultsSuite)
            XCUIDevice.shared.appearance = .light
            launchDuo(language: configuration.language, locale: configuration.locale)
            XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 20))
            if configuration.outer {
                setHinge(axis, angle: 0, outer: true)
                openWallet(named: "Duo Trip")
                XCTAssertTrue(app.staticTexts["WalletStatusBalance"].firstMatch.waitForExistence(timeout: 8))
            } else {
                setHinge(axis, angle: .pi, outer: false)
                XCUIDevice.shared.orientation = .landscapeLeft
                Thread.sleep(forTimeInterval: 1.0)
                openWallet(named: "Duo Trip")
                openOptionsMenu()
                let insightsTitle = configuration.language == "id" ? "Wawasan" : "Insights"
                tapMenuAction(insightsTitle)
                XCTAssertTrue(app.navigationBars[insightsTitle].waitForExistence(timeout: 8))
                XCTAssertTrue(element("InsightsChart").waitForExistence(timeout: 5))
            }
            Thread.sleep(forTimeInterval: 1.5)
            print("DUO_CAPTURE_READY \(configuration.id)")
            Thread.sleep(forTimeInterval: 12)
        }
    }

    // MARK: - T5.6d Language, appearance and text-size matrix

    func testLocalizationAppearanceAndTextSizeOnBothDisplays() throws {
        let axis = try hinge()
        let combinations: [(language: String, locale: String, dark: Bool, accessibility: Bool, walletsTitle: String, balance: String, insights: String, hasFocusDescription: String)] = [
            ("en", "en_US", false, false, "My Trip Wallets", "Balance", "Insights", "en-light-default"),
            ("en", "en_US", true, false, "My Trip Wallets", "Balance", "Insights", "en-dark-default"),
            ("en", "en_US", false, true, "My Trip Wallets", "Balance", "Insights", "en-light-ax"),
            ("en", "en_US", true, true, "My Trip Wallets", "Balance", "Insights", "en-dark-ax"),
            ("id", "id_ID", false, false, "Dompet Perjalanan Saya", "Saldo", "Wawasan", "id-light-default"),
            ("id", "id_ID", true, false, "Dompet Perjalanan Saya", "Saldo", "Wawasan", "id-dark-default"),
            ("id", "id_ID", false, true, "Dompet Perjalanan Saya", "Saldo", "Wawasan", "id-light-ax"),
            ("id", "id_ID", true, true, "Dompet Perjalanan Saya", "Saldo", "Wawasan", "id-dark-ax")
        ]

        for combination in combinations {
            app.terminate()
            XCUIDevice.shared.appearance = combination.dark ? .dark : .light
            launchDuo(language: combination.language, locale: combination.locale, accessibilityText: combination.accessibility)
            XCTAssertTrue(app.navigationBars[combination.walletsTitle].waitForExistence(timeout: 15), "Missing wallets title for \(combination.hasFocusDescription)")
            setHinge(axis, angle: 0, outer: true)
            let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Duo Trip").firstMatch
            XCTAssertTrue(cell.waitForExistence(timeout: 10), "Wallet missing for \(combination.hasFocusDescription)")
            cell.tap()
            XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
            let balanceTitle = app.staticTexts[combination.balance].firstMatch
            XCTAssertTrue(balanceTitle.waitForExistence(timeout: 5), "Missing \(combination.balance) for \(combination.hasFocusDescription)")
            let optionsButton = app.buttons["WalletOptionsButton"].firstMatch
            XCTAssertTrue(optionsButton.waitForExistence(timeout: 5))
            XCTAssertTrue(optionsButton.isHittable, "Options button not hittable for \(combination.hasFocusDescription)")
            let filterButton = app.buttons["filter"].firstMatch
            if filterButton.exists {
                XCTAssertGreaterThanOrEqual(filterButton.frame.width, 43.5, "Filter target below 44 pt for \(combination.hasFocusDescription)")
                XCTAssertGreaterThanOrEqual(filterButton.frame.height, 43.5, "Filter target below 44 pt for \(combination.hasFocusDescription)")
            }
            openOptionsMenu()
            let insightsAction = app.buttons[combination.insights].firstMatch
            XCTAssertTrue(insightsAction.waitForExistence(timeout: 5), "Missing Insights action for \(combination.hasFocusDescription)")
            insightsAction.tap()
            XCTAssertTrue(app.navigationBars[combination.insights].waitForExistence(timeout: 8), "Insights did not open for \(combination.hasFocusDescription)")
            XCTAssertTrue(element("InsightsTotalExpenses").waitForExistence(timeout: 5))
            XCTAssertTrue(element("InsightsChart").exists, "Chart missing for \(combination.hasFocusDescription)")

            app.navigationBars[combination.insights].buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 8))
            setHinge(axis, angle: .pi, outer: false)
            XCTAssertTrue(app.navigationBars["Duo Trip"].waitForExistence(timeout: 5), "Wallet detail lost on inner for \(combination.hasFocusDescription)")
            openOptionsMenu()
            XCTAssertTrue(app.buttons[combination.insights].firstMatch.waitForExistence(timeout: 5))
            app.buttons[combination.insights].firstMatch.tap()
            XCTAssertTrue(app.navigationBars[combination.insights].waitForExistence(timeout: 8))
            XCTAssertTrue(element("InsightsTotalExpenses").waitForExistence(timeout: 5), "Insights content missing on inner for \(combination.hasFocusDescription)")
            XCTAssertTrue(element("InsightsChart").exists, "Chart missing on inner for \(combination.hasFocusDescription)")
        }
    }
}
