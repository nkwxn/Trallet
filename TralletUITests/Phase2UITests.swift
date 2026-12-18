import XCTest

final class Phase2UITests: XCTestCase {
    private var storePath = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-phase2-\(UUID().uuidString).sqlite"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
    }

    private func launch() {
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-seed-audit",
            "-AppleLocale", "en_US",
            "-AppleLanguages", "(en)"
        ]
        app.launch()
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

    private func openAuditWallet() {
        let cell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.tap()
    }

    private func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    func testFloatingAddButtonOpensTransactionForm() {
        launch()
        openAuditWallet()

        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))

        // It hangs on the bottom-trailing corner of the screen.
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(addButton.frame.midX, window.midX)
        XCTAssertGreaterThan(addButton.frame.midY, window.midY)
        XCTAssertGreaterThanOrEqual(addButton.frame.width, 44)

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "FloatingAddButton"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        addButton.tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        app.navigationBars["New Transaction"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    func testFloatingAddButtonHiddenForArchivedWallet() {
        launch()
        openAuditWallet()

        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))

        tapArchiveFromWalletMenu()
        XCTAssertTrue(app.navigationBars["Audit Trip (Archived)"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["AddTransactionButton"].firstMatch.exists)

        tapArchiveFromWalletMenu()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["AddTransactionButton"].firstMatch.waitForExistence(timeout: 5))
    }

    func testArchiveAndRestoreFromWalletListSwipeActions() {
        launch()

        let activeCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip").firstMatch
        XCTAssertTrue(activeCell.waitForExistence(timeout: 10))
        activeCell.swipeLeft()

        let archiveAction = app.buttons["Archive"].firstMatch
        XCTAssertTrue(archiveAction.waitForExistence(timeout: 5))
        archiveAction.tap()

        // Archiving switches to the Archived tab and shows the archived cell.
        let archivedCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip (Archived)").firstMatch
        XCTAssertTrue(archivedCell.waitForExistence(timeout: 10))
        archivedCell.swipeLeft()

        let restoreAction = app.buttons["Restore"].firstMatch
        XCTAssertTrue(restoreAction.waitForExistence(timeout: 5))
        restoreAction.tap()

        // Restoring returns to the Active tab with the normal name.
        XCTAssertTrue(
            app.tables["WalletList"].cells
                .containing(.staticText, identifier: "Audit Trip")
                .firstMatch
                .waitForExistence(timeout: 10)
        )
    }

    func testFilterSheetOpensFromSearchBarAndCancels() {
        launch()
        openAuditWallet()

        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))

        // The filter sits beside the search field as a 44-point trailing
        // button with accessibility identifier "filter".
        let bookmark = app.buttons["filter"].firstMatch
        XCTAssertTrue(bookmark.waitForExistence(timeout: 5))
        bookmark.tap()

        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 5))

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "FilterSheetBackground"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        app.navigationBars["Filters"].buttons["Cancel"].tap()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
    }

    func testSortMenuIsAvailableNextToHistoryTitle() {
        launch()
        openAuditWallet()

        let sortButton = app.buttons["SortTransactionsButton"].firstMatch
        XCTAssertTrue(sortButton.waitForExistence(timeout: 10))
        sortButton.tap()

        let oldest = app.buttons["Oldest first"].firstMatch
        XCTAssertTrue(oldest.waitForExistence(timeout: 5))
        oldest.tap()

        XCTAssertTrue(app.tables["TransactionHistory"].cells["TransactionRow"].firstMatch.waitForExistence(timeout: 5))
    }

    func testArchiveAndRestoreFromWalletDetail() {
        launch()
        openAuditWallet()

        tapArchiveFromWalletMenu()

        // The detail title reflects read-only archived state immediately.
        XCTAssertTrue(app.navigationBars["Audit Trip (Archived)"].waitForExistence(timeout: 5))
        goBack()

        // Archived wallets live in the second segment.
        let archivedSegment = app.buttons["Archived"].firstMatch
        XCTAssertTrue(archivedSegment.waitForExistence(timeout: 5))
        archivedSegment.tap()

        let archivedCell = app.tables["WalletList"].cells.containing(.staticText, identifier: "Audit Trip (Archived)").firstMatch
        XCTAssertTrue(archivedCell.waitForExistence(timeout: 10))
        archivedCell.tap()

        tapArchiveFromWalletMenu()
        XCTAssertTrue(app.navigationBars["Audit Trip"].waitForExistence(timeout: 5))
        goBack()

        let activeSegment = app.buttons["Active"].firstMatch
        XCTAssertTrue(activeSegment.waitForExistence(timeout: 5))
        activeSegment.tap()
        XCTAssertTrue(
            app.tables["WalletList"].cells
                .containing(.staticText, identifier: "Audit Trip")
                .firstMatch
                .waitForExistence(timeout: 10)
        )
    }

    func testSearchScopesToSelectedWalletAndHandlesNoMatches() {
        launch()
        openAuditWallet()

        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 10))
        searchField.tap()
        searchField.typeText("Transport")

        let transportRow = app.tables["TransactionHistory"].cells
            .matching(identifier: "TransactionRow")
            .containing(.staticText, identifier: "Transport")
            .firstMatch
        XCTAssertTrue(transportRow.waitForExistence(timeout: 5))
        XCTAssertFalse(
            app.tables["TransactionHistory"].cells
                .matching(identifier: "TransactionRow")
                .containing(.staticText, identifier: "Food")
                .firstMatch
                .exists
        )

        for _ in 0..<"Transport".count {
            searchField.typeText(XCUIKeyboardKey.delete.rawValue)
        }
        searchField.typeText("zzz")

        XCTAssertTrue(app.tables["TransactionHistory"].cells["NoTransactionResults"].firstMatch.waitForExistence(timeout: 5))
    }
}
