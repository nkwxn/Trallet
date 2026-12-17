import XCTest

final class Phase4UITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-phase4-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.phase4.\(UUID().uuidString)"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
    }

    // MARK: - Helpers

    private func launch(seedArgument: String = "-uitest-seed-phase4") {
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            seedArgument,
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func openWallet(named name: String) {
        let walletsTab = app.buttons["Wallets"].firstMatch
        if walletsTab.exists { walletsTab.tap() }
        let list = app.tables["WalletList"]
        let cell = list.cells.containing(.staticText, identifier: name).firstMatch
        var swipes = 0
        while (!cell.exists || !cell.isHittable) && swipes < 5 {
            list.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Wallet cell not found: \(name)")
        cell.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 5), "Wallet detail did not open: \(name)")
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

    private func openInsights(walletName: String, assertLargeTitle: Bool = true) {
        openOptionsMenu()
        tapMenuAction("Insights")
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5), "Insights did not open")
        guard assertLargeTitle else { return }
        let largeTitle = app.navigationBars["Insights"].staticTexts["Insights"].firstMatch
        XCTAssertTrue(largeTitle.waitForExistence(timeout: 5))
        let deadline = Date().addingTimeInterval(3)
        while largeTitle.frame.height <= 28 && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertGreaterThan(
            largeTitle.frame.height,
            28,
            "Expected visible large Insights title"
        )
    }

    private func backFromInsights() {
        let back = app.navigationBars["Insights"].buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
    }

    private func backFromWalletDetail(named name: String) {
        let back = app.navigationBars[name].buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 5))
    }

    private func assertLabel(
        _ identifier: String,
        contains fragments: [String],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let target = element(identifier)
        if !target.waitForExistence(timeout: 5) {
            print("Missing element \(identifier). Hierarchy:\n\(app.debugDescription)")
            XCTFail("Element not found: \(identifier)", file: file, line: line)
            return
        }
        for fragment in fragments {
            XCTAssertTrue(
                target.label.contains(fragment),
                "Expected \(identifier) label to contain '\(fragment)', got '\(target.label)'",
                file: file,
                line: line
            )
        }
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

    private func addScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - Insights acceptance

    func testInsightsShowsAcceptanceValuesAndReturnsToWalletDetail() {
        launch()
        openWallet(named: "Insights Trip")
        openInsights(walletName: "Insights Trip")

        assertLabel("InsightsTotalExpenses", contains: ["125.00", "USD"])

        let food = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Food, ", "60%"))
            .firstMatch
        XCTAssertTrue(food.waitForExistence(timeout: 5))
        let transport = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Transport, ", "40%"))
            .firstMatch
        XCTAssertTrue(transport.waitForExistence(timeout: 5))

        assertLabel("InsightsCashAmount", contains: ["75.00", "USD"])
        assertLabel("InsightsCardAmount", contains: ["50.00", "USD"])
        XCTAssertTrue(element("InsightsChartSummary").waitForExistence(timeout: 5))
        XCTAssertTrue(element("InsightsChart").waitForExistence(timeout: 5))
        XCTAssertFalse(element("InsightsArchivedBadge").exists)
        XCTAssertFalse(element("InsightsHomeEquivalentUnavailable").exists)
        addScreenshot("InsightsOverview")

        app.swipeUp()
        addScreenshot("InsightsChartAndPaymentMethods")

        backFromInsights()
        XCTAssertTrue(app.navigationBars["Insights Trip"].waitForExistence(timeout: 5))
    }

    func testEditingAndDeletingTransactionsUpdatesInsightsWithoutManualRefresh() {
        launch()
        openWallet(named: "Insights Trip")

        let foodRow = app.tables["TransactionHistory"].cells
            .matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Food")
            .firstMatch
        XCTAssertTrue(foodRow.waitForExistence(timeout: 5))
        foodRow.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))
        app.navigationBars["View Transaction"].buttons["Edit"].tap()
        XCTAssertTrue(app.navigationBars["Update Transaction"].waitForExistence(timeout: 5))
        replaceAmount(with: "80")
        app.navigationBars["Update Transaction"].buttons["SaveTransactionButton"].tap()
        XCTAssertTrue(app.staticTexts["USD 80.00"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Insights Trip"].waitForExistence(timeout: 5))

        openInsights(walletName: "Insights Trip")
        assertLabel("InsightsTotalExpenses", contains: ["130.00"])
        assertLabel("InsightsCashAmount", contains: ["80.00"])
        let updatedFood = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Food, ", "61.54%"))
            .firstMatch
        XCTAssertTrue(updatedFood.waitForExistence(timeout: 5))

        backFromInsights()
        let transportRow = app.tables["TransactionHistory"].cells
            .matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Transport")
            .firstMatch
        XCTAssertTrue(transportRow.waitForExistence(timeout: 5))
        transportRow.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))
        app.toolbars.buttons["DeleteTransactionButton"].firstMatch.tap()
        let confirm = app.alerts.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.navigationBars["Insights Trip"].waitForExistence(timeout: 5))

        openInsights(walletName: "Insights Trip")
        assertLabel("InsightsTotalExpenses", contains: ["80.00"])
        assertLabel("InsightsCashAmount", contains: ["80.00"])
        assertLabel("InsightsCardAmount", contains: ["0.00"])
        let finalFood = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Food, ", "100%"))
            .firstMatch
        XCTAssertTrue(finalFood.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Transport, ")).firstMatch.exists)
    }

    func testInsightsSupportsLargestAccessibilityTextSize() {
        launch(seedArgument: "-uitest-seed-phase4-focused")
        openWallet(named: "Insights Trip")
        // At accessibility text sizes UIKit collapses the navigation title to
        // inline; the default-size tests assert the visible large title.
        openInsights(walletName: "Insights Trip", assertLargeTitle: false)

        assertLabel("InsightsTotalExpenses", contains: ["125.00", "USD"])
        let food = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Food, ", "60%"))
            .firstMatch
        XCTAssertTrue(food.waitForExistence(timeout: 5))
        assertLabel("InsightsChartSummary", contains: ["125.00"])
        assertLabel("InsightsChart", contains: [])
        app.swipeUp()
        assertLabel("InsightsCashAmount", contains: ["75.00"])
        assertLabel("InsightsCardAmount", contains: ["50.00"])
        addScreenshot("InsightsAccessibilityLarge")
    }

    // MARK: - Empty, funding and archived states

    func testFundingOnlyAndArchivedWalletInsights() {
        launch()
        openWallet(named: "Funding Only")
        openInsights(walletName: "Funding Only")

        assertLabel("InsightsTotalExpenses", contains: ["0.00"])
        assertLabel("InsightsEmptyState", contains: ["No expenses yet", "Funding is recorded"])
        XCTAssertFalse(element("InsightsChart").exists)
        addScreenshot("InsightsFundingOnly")

        backFromInsights()
        backFromWalletDetail(named: "Funding Only")

        let archivedSegment = app.buttons["Archived"].firstMatch
        XCTAssertTrue(archivedSegment.waitForExistence(timeout: 5))
        archivedSegment.tap()
        let archivedCell = app.tables["WalletList"].cells
            .containing(.staticText, identifier: "Archived Insights (Archived)")
            .firstMatch
        XCTAssertTrue(archivedCell.waitForExistence(timeout: 5))
        archivedCell.tap()
        XCTAssertTrue(app.navigationBars["Archived Insights (Archived)"].waitForExistence(timeout: 5))

        openOptionsMenu()
        let exportAction = app.buttons["Export CSV"].firstMatch
        XCTAssertTrue(exportAction.waitForExistence(timeout: 5))
        XCTAssertTrue(exportAction.isEnabled, "Archived wallets should remain exportable")
        tapMenuAction("Insights")
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))

        XCTAssertTrue(element("InsightsArchivedBadge").waitForExistence(timeout: 5))
        assertLabel("InsightsTotalExpenses", contains: ["42.00"])
        let customCategory = app.descendants(matching: .any)
            .matching(NSPredicate(
                format: "label BEGINSWITH %@ AND label CONTAINS %@",
                "Custom Category With A Very Long Name For Wrapping, ",
                "100%"
            ))
            .firstMatch
        XCTAssertTrue(customCategory.waitForExistence(timeout: 5))
        XCTAssertTrue(element("InsightsChart").waitForExistence(timeout: 5))
        addScreenshot("InsightsArchivedLongCategory")
    }

    // MARK: - Unknown dates and partial home coverage

    func testUnknownDatesDisclosureAndPartialHomeCurrencyCoverage() {
        launch()
        openWallet(named: "Unknown Dates")
        openInsights(walletName: "Unknown Dates")

        assertLabel("InsightsTotalExpenses", contains: ["17.00"])
        XCTAssertTrue(element("InsightsChartSummary").waitForExistence(timeout: 5))
        XCTAssertTrue(element("InsightsChart").waitForExistence(timeout: 5))
        assertLabel("InsightsUndatedDisclosure", contains: ["7.00", "no recorded date", "not shown in the chart"])
        app.swipeUp()
        addScreenshot("InsightsUnknownDates")

        backFromInsights()
        backFromWalletDetail(named: "Unknown Dates")

        openWallet(named: "Partial Home")
        openInsights(walletName: "Partial Home")
        assertLabel("InsightsTotalExpenses", contains: ["40.00"])
        assertLabel(
            "InsightsHomeEquivalentPartial",
            contains: ["Converted subtotal", "22.50", "EUR", "1 of 2", "not the full trip total"]
        )
        XCTAssertFalse(element("InsightsHomeEquivalentComplete").exists)
        app.swipeUp()
        addScreenshot("InsightsPartialHomeCoverage")

        backFromInsights()
        backFromWalletDetail(named: "Partial Home")

        openWallet(named: "Missing Rates")
        openInsights(walletName: "Missing Rates")
        assertLabel("InsightsTotalExpenses", contains: ["12.00"])
        assertLabel(
            "InsightsHomeEquivalentUnavailable",
            contains: ["Home currency equivalent", "no expenses have stored exchange rates"]
        )
        XCTAssertFalse(element("InsightsHomeEquivalentPartial").exists)
        XCTAssertFalse(element("InsightsHomeEquivalentComplete").exists)
    }

    // MARK: - Export

    func testExportCSVExplainsContentsAndPresentsNativeShareSheet() {
        launch()
        openWallet(named: "Insights Trip")
        openOptionsMenu()
        tapMenuAction("Export CSV")

        let alert = app.alerts["Export CSV?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        let explanation = alert.staticTexts
            .containing(NSPredicate(format: "label CONTAINS %@", "Receipt images, locations, coordinates"))
            .firstMatch
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        addScreenshot("ExportConfirmation")
        alert.buttons["Export CSV"].tap()

        let activityList = app.otherElements["ActivityListView"].firstMatch
        let activityContent = app.otherElements["ActivityContentView"].firstMatch
        let appeared = activityList.waitForExistence(timeout: 15) || activityContent.waitForExistence(timeout: 5)
        if !appeared {
            XCTFail("Native share sheet did not appear. Hierarchy:\n\(app.debugDescription)")
        }
        XCTAssertFalse(element("ExportProgressView").exists)
        addScreenshot("ExportShareSheet")

        let close = app.buttons["Close"].firstMatch
        if close.waitForExistence(timeout: 3) {
            close.tap()
        } else if activityList.exists {
            activityList.swipeDown()
        } else {
            activityContent.swipeDown()
        }
        XCTAssertTrue(app.navigationBars["Insights Trip"].waitForExistence(timeout: 10))
    }
}
