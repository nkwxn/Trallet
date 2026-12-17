import XCTest

/// Cold-launch benchmark for the PRD §7 target: launch to a usable wallet list
/// within 2 seconds. Isolated store and preferences are used per run.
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
}
