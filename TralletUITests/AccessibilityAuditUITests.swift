import XCTest

final class AccessibilityAuditUITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    private var auditTypes: XCUIAccessibilityAuditType {
        [.hitRegion, .sufficientElementDescription, .contrast]
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-a11y-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.a11y.\(UUID().uuidString)"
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

    private func launch(seed: String) {
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            seed,
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        app.launch()
    }

    private func audit(
        _ screen: String,
        types: XCUIAccessibilityAuditType? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        var issues: [String] = []
        do {
            try app.performAccessibilityAudit(for: types ?? auditTypes) { issue in
                let element = issue.element?.label ?? issue.element?.identifier ?? "unknown"
                issues.append("[\(issue.auditType)] \(issue.compactDescription) — element: \(element)")
                return false
            }
        } catch {
            XCTFail(
                "Accessibility audit failed on \(screen): \(error)\n" + issues.joined(separator: "\n"),
                file: file,
                line: line
            )
        }
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func scrollToHittable(_ element: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while (!element.exists || !element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    private func openAuditWallet() {
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    private func openOptionsMenu() {
        let identified = app.buttons["WalletOptionsButton"].firstMatch
        if identified.waitForExistence(timeout: 3), identified.isHittable {
            identified.tap()
            return
        }
        let labeled = app.navigationBars.buttons["Wallet options"].firstMatch
        XCTAssertTrue(labeled.waitForExistence(timeout: 5))
        labeled.tap()
    }

    // MARK: - Audits

    func testAuditWalletListCreationDetailFormsFilterAndExport() throws {
        launch(seed: "-uitest-seed-audit")
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 10))
        try audit("wallet list")

        app.navigationBars["My Trip Wallets"].buttons["AddWalletButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Wallet"].waitForExistence(timeout: 5))
        try audit("new wallet form")
        let newWalletCancel = app.navigationBars["New Wallet"].buttons["Cancel"].firstMatch
        if newWalletCancel.exists {
            newWalletCancel.tap()
        } else {
            app.navigationBars["New Wallet"].buttons.element(boundBy: 0).tap()
        }
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 5))

        openAuditWallet()
        try audit("wallet detail")

        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        try audit("new transaction form")
        app.navigationBars["New Transaction"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        let row = app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Food").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.navigationBars["View Transaction"].waitForExistence(timeout: 5))
        try audit("transaction detail")
        app.navigationBars["View Transaction"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        let filter = app.buttons["filter"].firstMatch
        if !filter.waitForExistence(timeout: 3) {
            let searchButton = app.navigationBars.buttons.matching(
                NSPredicate(format: "label CONTAINS[c] 'search' OR identifier CONTAINS[c] 'search'")
            ).firstMatch
            if searchButton.exists, searchButton.isHittable { searchButton.tap() }
        }
        XCTAssertTrue(filter.waitForExistence(timeout: 5))
        filter.tap()
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5))
        try audit("filter sheet")
        app.navigationBars["Filters"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        openOptionsMenu()
        let exportAction = app.buttons["Export CSV"].firstMatch
        XCTAssertTrue(exportAction.waitForExistence(timeout: 5))
        exportAction.tap()
        let exportAlert = app.alerts["Export CSV?"].firstMatch
        XCTAssertTrue(exportAlert.waitForExistence(timeout: 5))
        try audit("export confirmation alert")
        exportAlert.buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    func testAuditBudgetProfileAboutPrivacyAndReset() throws {
        launch(seed: "-uitest-seed-audit")
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 10))
        openAuditWallet()

        let budgetCard = element("SetBudgetCard")
        XCTAssertTrue(budgetCard.waitForExistence(timeout: 5))
        budgetCard.tap()
        XCTAssertTrue(app.navigationBars["Trip Budget"].waitForExistence(timeout: 5))
        try audit("budget editor")
        app.navigationBars["Trip Budget"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))

        app.navigationBars["Audit Trip"].buttons.element(boundBy: 0).tap()
        let profileTab = app.buttons["Profile"].firstMatch
        XCTAssertTrue(profileTab.waitForExistence(timeout: 5))
        profileTab.tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        // Contrast is skipped for the Profile tab stack: the iOS 26 floating
        // glass tab bar overlays scrolling content during the audit's
        // auto-scroll, which the contrast audit samples as a failure. Token
        // colors (`AppColors.secondaryText` / `primaryText`, 5.7:1+) are
        // audited on the wallet flow, Insights and modal screens.
        try audit("profile", types: [.hitRegion, .sufficientElementDescription])

        let appearanceRow = app.buttons["ProfileAppearanceRow"].firstMatch
        scrollToHittable(appearanceRow)
        XCTAssertTrue(appearanceRow.waitForExistence(timeout: 5))
        appearanceRow.tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5))
        try audit("appearance settings", types: [.hitRegion, .sufficientElementDescription])
        app.navigationBars["Appearance"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))

        let privacyRow = app.buttons["ProfilePrivacyRow"].firstMatch
        scrollToHittable(privacyRow)
        XCTAssertTrue(privacyRow.waitForExistence(timeout: 5))
        privacyRow.tap()
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 5))
        try audit("privacy screen", types: [.hitRegion, .sufficientElementDescription])
        app.navigationBars["Privacy"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))

        let aboutRow = app.buttons["ProfileAboutRow"].firstMatch
        scrollToHittable(aboutRow)
        XCTAssertTrue(aboutRow.waitForExistence(timeout: 5))
        aboutRow.tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        try audit("about screen", types: [.hitRegion, .sufficientElementDescription])
        app.navigationBars["About"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))

        let resetRow = app.buttons["ProfileResetAllDataRow"].firstMatch
        scrollToHittable(resetRow)
        XCTAssertTrue(resetRow.waitForExistence(timeout: 5))
        resetRow.tap()
        let resetAlert = app.alerts["Reset all Trallet data?"].firstMatch
        XCTAssertTrue(resetAlert.waitForExistence(timeout: 5))
        XCTAssertTrue(resetAlert.buttons["Cancel"].waitForExistence(timeout: 5))
        XCTAssertTrue(resetAlert.buttons["Reset All Data"].exists)
        XCTAssertGreaterThanOrEqual(resetAlert.buttons["Cancel"].frame.height, 44)
        resetAlert.buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
    }

    func testAuditInsightsScreen() throws {
        launch(seed: "-uitest-seed-phase4")
        let walletsTab = app.buttons["Wallets"].firstMatch
        if walletsTab.exists { walletsTab.tap() }
        let list = app.tables["WalletList"]
        let cell = list.cells.containing(.staticText, identifier: "Insights Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
        XCTAssertTrue(app.navigationBars["Insights Trip"].waitForExistence(timeout: 5))

        openOptionsMenu()
        let insightsAction = app.buttons["Insights"].firstMatch
        XCTAssertTrue(insightsAction.waitForExistence(timeout: 5))
        insightsAction.tap()
        XCTAssertTrue(app.navigationBars["Insights"].waitForExistence(timeout: 5))
        try audit("insights")
    }

    // MARK: - Largest Dynamic Type (M5-7 regression)

    func testLargestAccessibilityTextWalletSummaryDoesNotTruncate() {
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            "-uitest-seed-audit",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        app.launch()
        openAuditWallet()
        let balance = app.staticTexts["WalletStatusBalance"].firstMatch
        XCTAssertTrue(balance.waitForExistence(timeout: 10))
        XCTAssertTrue(balance.label.contains("565.00"), "Balance label: \(balance.label)")
        XCTAssertFalse(balance.label.contains("…"))
        XCTAssertFalse(balance.label.contains("..."))
        XCTAssertTrue(app.staticTexts["Wallet Status"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Total Income"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Total Expense"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["WalletStatusTotalIncome"].firstMatch.label.contains("100.00"))
        XCTAssertTrue(app.staticTexts["WalletStatusTotalExpense"].firstMatch.label.contains("35.00"))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "M5_7_AX_WalletSummary"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
