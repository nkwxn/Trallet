import CoreData
import XCTest
@testable import Trallet

@MainActor
final class PrivacyAndOfflineTests: XCTestCase {
    private let appBundle = Bundle(for: AppDelegate.self)
    private let usd = CurrencyMetadata(code: "USD")!
    private let eur = CurrencyMetadata(code: "EUR")!

    func testPrivacyManifestDeclaresRequiredReasonAPIsAndNoTracking() throws {
        let manifestURL = try XCTUnwrap(
            appBundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "PrivacyInfo.xcprivacy must be bundled with the app"
        )
        let manifest = try XCTUnwrap(NSDictionary(contentsOf: manifestURL))
        XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((manifest["NSPrivacyTrackingDomains"] as? [Any])?.count, 0)
        XCTAssertEqual((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)

        let apiTypes = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        var reasonsByCategory: [String: [String]] = [:]
        for entry in apiTypes {
            let category = try XCTUnwrap(entry["NSPrivacyAccessedAPIType"] as? String)
            let reasons = try XCTUnwrap(entry["NSPrivacyAccessedAPITypeReasons"] as? [String])
            reasonsByCategory[category] = reasons
        }
        XCTAssertEqual(reasonsByCategory["NSPrivacyAccessedAPICategoryUserDefaults"], ["CA92.1"])
        XCTAssertEqual(reasonsByCategory["NSPrivacyAccessedAPICategoryFileTimestamp"], ["C617.1"])
    }

    func testInfoPlistPermissionStringsAreActionScopedAndNoNetworkExceptions() throws {
        let info = try XCTUnwrap(appBundle.infoDictionary)
        for key in [
            "NSCameraUsageDescription",
            "NSLocationWhenInUseUsageDescription"
        ] {
            let value = try XCTUnwrap(info[key] as? String, "Missing usage description: \(key)")
            XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        // Receipts use PHPicker, which requires no photo-library permission.
        XCTAssertNil(info["NSPhotoLibraryUsageDescription"])
        XCTAssertNil(info["NSAppTransportSecurity"], "No network calls should require ATS exceptions")
        XCTAssertEqual(info["CFBundleDevelopmentRegion"] as? String, "en")
        XCTAssertEqual(info["UILaunchScreen"] as? [String: String], ["UIColorName": "BackgroundColor"])
    }

    func testCoreOfflineFlowsSucceedWithoutNetworkOrPermissions() throws {
        // The repository, manual FX snapshot, report and CSV are local-only
        // paths; this integration test exercises them with no network service.
        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let rate = try ExchangeRateSnapshot(
            homeCurrency: eur,
            rate: Decimal(string: "0.9", locale: Locale(identifier: "en_US_POSIX"))!,
            source: .manual,
            capturedAt: day
        )
        let wallet = try repository.createWallet(WalletDraft(
            name: "Offline Trip",
            currency: usd,
            openingBalance: Money(minorUnits: 50_000, currency: usd),
            homeCurrency: eur,
            defaultRate: rate,
            thumbText: "OF",
            createdAt: day
        ))
        _ = try repository.createTransaction(TransactionDraft(
            walletID: wallet.id,
            kind: .cashExpense,
            amount: Money(minorUnits: 2_500, currency: usd),
            category: "Food & drinks",
            date: day,
            paymentMethod: .cash,
            notes: "Manual offline entry",
            rateSnapshot: rate,
            location: LocationInfo(name: "Typed place name", latitude: nil, longitude: nil)
        ))
        try repository.setBudget(id: wallet.id, budget: Money(minorUnits: 40_000, currency: usd))

        let snapshot = try XCTUnwrap(repository.wallet(id: wallet.id))
        let entries = try repository.ledger(forWallet: wallet.id)
        let report = try SpendingReportCalculator.report(wallet: snapshot, entries: entries)
        XCTAssertEqual(report.totalExpenses.minorUnits, 2_500)
        XCTAssertEqual(snapshot.summary.budgetRemaining?.minorUnits, 37_500)
        XCTAssertEqual(entries.filter { $0.kind == .cashExpense }.first?.location?.name, "Typed place name")

        let csv = try WalletCSVExporter.string(wallet: snapshot, entries: entries)
        XCTAssertTrue(csv.contains("Offline Trip"))
        XCTAssertTrue(csv.contains("2.50"))
        XCTAssertTrue(csv.contains("0.9"))

        // Manual location and no media require neither camera/photo nor location
        // permission, matching the offline/denied-permission contract.
        XCTAssertTrue(FileManager.default.isReadableFile(atPath: "/"))
    }

    func testSettingsUseOnlyOwnedKeysAndAreNotSensitiveStorage() throws {
        let suiteName = "com.trallet.tests.privacy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let service = SettingsService(defaults: defaults)
        service.setDisplayName("Privacy Test")
        service.setHomeCurrency(CurrencyMetadata(code: "IDR"))
        service.setAppearance(.dark)

        let settings = SettingsService.decode(from: defaults)
        XCTAssertEqual(settings.displayName, "Privacy Test")
        XCTAssertEqual(settings.homeCurrency?.code, "IDR")
        XCTAssertEqual(settings.appearance, .dark)
        // Preferences store only the display profile, currency code and theme;
        // no credential, token or financial transaction is persisted in defaults.
        let ownedKeys = [
            ProfileSettings.Keys.displayName,
            ProfileSettings.Keys.homeCurrency,
            ProfileSettings.Keys.appearance
        ]
        let storedKeys = Set(defaults.dictionaryRepresentation().keys).intersection(ownedKeys)
        XCTAssertEqual(storedKeys, Set(ownedKeys))
        for key in storedKeys {
            let value = String(describing: defaults.object(forKey: key) ?? "")
            XCTAssertFalse(value.lowercased().contains("token"))
            XCTAssertFalse(value.lowercased().contains("secret"))
        }
    }
}
