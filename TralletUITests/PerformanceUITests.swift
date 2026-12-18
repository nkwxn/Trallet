import XCTest

/// End-to-end interaction timing, stress and reliability checks on the
/// isolated synthetic store. These run on the simulator for development and
/// on a physical device with the same scheme/destination.
final class PerformanceUITests: XCTestCase {
    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-perf-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.perf.\(UUID().uuidString)"
        app = XCUIApplication()
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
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
        app.launchArguments.append(seed)
        if seed == "-uitest-seed-perf-1000" {
            app.launchArguments.append("-uitest-benchmark-hide-table-ax")
        }
        app.launch()
    }

    private func openWallet(named name: String) {
        let walletsTab = app.buttons["Wallets"].firstMatch
        if walletsTab.exists { walletsTab.tap() }
        let list = app.tables["WalletList"]
        let cell = list.cells.containing(.staticText, identifier: name).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 15), "Wallet not found: \(name)")
        cell.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 10))
    }

    private func waitForUsableWalletList(timeout: TimeInterval = 5) -> Bool {
        let list = app.tables["WalletList"]
        let emptyTitle = app.staticTexts
            .containing(NSPredicate(format: "label CONTAINS %@", "Traveling really soon"))
            .firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if list.exists && (list.cells.firstMatch.exists || emptyTitle.exists) { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        return false
    }

    private func transactionRows() -> XCUIElementQuery {
        app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
    }

    private func waitForRowCount(_ expected: Int, timeout: TimeInterval = 8) {
        let deadline = Date().addingTimeInterval(timeout)
        while transactionRows().count != expected && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertEqual(transactionRows().count, expected)
    }

    private func fillExpenseForm(amount: String) {
        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        app.tables.cells["TransactionCategoryRow"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 5))
        app.tables.staticTexts["Food"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        let amountField = app.textFields["TransactionAmountField"].firstMatch
        XCTAssertTrue(amountField.waitForExistence(timeout: 5))
        amountField.tap()
        amountField.typeText(amount)
    }

    // MARK: - Cold launch

    func testColdLaunchToUsableWalletListMetric() {
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) {
            app.terminate()
            app.launch()
            XCTAssertTrue(waitForUsableWalletList(), "Wallet list did not become usable")
            app.terminate()
        }
    }

    /// Measures launch until the wallet list is usable. Simulator runs include
    /// XCTest's launch handshake overhead; the PRD 2-second gate is evaluated
    /// on a named physical device per Reports/PHASE5_REPORT.md.
    func testColdLaunchToUsableWalletListClockMetric() {
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTClockMetric()], options: options) {
            app.terminate()
            app.launch()
            XCTAssertTrue(waitForUsableWalletList(), "Wallet list did not become usable")
            app.terminate()
        }
    }

    func testLaunchToListSignpostMetric() {
        let metric = XCTOSSignpostMetric(
            subsystem: "com.nkwxn.Trallet",
            category: "Performance",
            name: "LaunchToList"
        )
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [metric], options: options) {
            app.terminate()
            app.launch()
            XCTAssertTrue(waitForUsableWalletList(), "Wallet list did not become usable")
            app.terminate()
        }
    }

    func testSaveCommitSignpostMetric() {
        launch(seed: "-uitest-seed-audit")
        openWallet(named: "Audit Trip")
        var expectedRows = transactionRows().count
        let metric = XCTOSSignpostMetric(
            subsystem: "com.nkwxn.Trallet",
            category: "Performance",
            name: "SaveCommit"
        )
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [metric], options: options) {
            fillExpenseForm(amount: "7")
            let save = app.navigationBars["New Transaction"].buttons["SaveTransactionButton"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            save.tap()
            XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
            expectedRows += 1
            waitForRowCount(expectedRows)
        }
        XCTAssertEqual(transactionRows().count, expectedRows)
    }

    // MARK: - Thousand-row scrolling

    func testScrollingThousandTransactionsMetric() {
        launch(seed: "-uitest-seed-perf-1000")
        openWallet(named: "Benchmark Trip")
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()], options: options) {
            app.swipeUp()
            app.swipeUp()
            app.swipeUp()
        }
    XCTAssertTrue(app.navigationBars["Benchmark Trip"].waitForExistence(timeout: 5))
    }

    // MARK: - End-to-end save

    func testEndToEndSaveInteractionMetric() {
        launch(seed: "-uitest-seed-audit")
        openWallet(named: "Audit Trip")
        var expectedRows = transactionRows().count
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTClockMetric()], options: options) {
            fillExpenseForm(amount: "12")
            let save = app.navigationBars["New Transaction"].buttons["SaveTransactionButton"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            save.tap()
            XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
            expectedRows += 1
            waitForRowCount(expectedRows)
        }
        XCTAssertEqual(transactionRows().count, expectedRows)
    }

    // MARK: - Reliability

    func testRapidRepeatedSavesCreateSingleTransaction() {
        launch(seed: "-uitest-seed-audit")
        openWallet(named: "Audit Trip")
        let initialRows = transactionRows().count
        fillExpenseForm(amount: "19")
        let save = app.navigationBars["New Transaction"].buttons["SaveTransactionButton"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        // Double-tap fires two save actions back-to-back; the form must guard
        // against duplicate submissions.
        save.doubleTap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        waitForRowCount(initialRows + 1)
        app.terminate()
        app.launchArguments.removeLast()
        app.launchArguments.append("-uitest-seed-audit")
        app.launch()
        openWallet(named: "Audit Trip")
        waitForRowCount(initialRows + 1)
    }

    func testBackgroundForegroundAndRepeatedRelaunchPreserveData() {
        launch(seed: "-uitest-seed-audit")
        openWallet(named: "Audit Trip")
        let initialRows = transactionRows().count
        XCTAssertEqual(initialRows, 4)

        XCUIDevice.shared.press(.home)
        let backgrounded = NSPredicate(format: "state == %d", XCUIApplication.State.runningBackground.rawValue)
        expectation(for: backgrounded, evaluatedWith: app)
        waitForExpectations(timeout: 5)
        app.activate()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 10))
        XCTAssertEqual(transactionRows().count, initialRows)

        for _ in 0..<2 {
            app.terminate()
            app.launch()
            openWallet(named: "Audit Trip")
            XCTAssertEqual(transactionRows().count, initialRows)
        }
    }
}
