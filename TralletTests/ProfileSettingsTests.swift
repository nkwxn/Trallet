import CoreData
import XCTest
@testable import Trallet

@MainActor
final class ProfileSettingsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var container: NSPersistentContainer!
    private var repository: CoreDataLedgerRepository!

    override func setUp() {
        super.setUp()
        suiteName = "com.trallet.tests.profile.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        container = TestStoreFactory.inMemoryContainer()
        repository = CoreDataLedgerRepository(context: container.viewContext)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        container = nil
        repository = nil
        super.tearDown()
    }

    private var usd: CurrencyMetadata { CurrencyMetadata(code: "USD")! }
    private var sgd: CurrencyMetadata { CurrencyMetadata(code: "SGD")! }
    private var idr: CurrencyMetadata { CurrencyMetadata(code: "IDR")! }

    // MARK: - Defaults and validation

    func testDefaultSettingsForEmptyStore() {
        let service = SettingsService(defaults: defaults)
        XCTAssertEqual(service.profile, .default)
        XCTAssertNil(service.profile.displayName)
        XCTAssertNil(service.profile.homeCurrency)
        XCTAssertEqual(service.profile.appearance, .system)
    }

    func testDisplayNameTrimmedPersistsAcrossRestart() {
        let service = SettingsService(defaults: defaults)
        service.setDisplayName("  Nico  ")
        XCTAssertEqual(service.profile.displayName, "Nico")
        XCTAssertEqual(defaults.string(forKey: ProfileSettings.Keys.displayName), "Nico")

        let relaunched = SettingsService(defaults: defaults)
        XCTAssertEqual(relaunched.profile.displayName, "Nico")
    }

    func testEmptyOrWhitespaceDisplayNameIsUnset() {
        let service = SettingsService(defaults: defaults)
        service.setDisplayName("Nico")
        service.setDisplayName("   \n ")
        XCTAssertNil(service.profile.displayName)
        XCTAssertNil(defaults.string(forKey: ProfileSettings.Keys.displayName))
    }

    func testUnicodeDisplayNameIsPreserved() {
        let service = SettingsService(defaults: defaults)
        service.setDisplayName("  Nícolas 西蒙  ")
        XCTAssertEqual(service.profile.displayName, "Nícolas 西蒙")

        let relaunched = SettingsService(defaults: defaults)
        XCTAssertEqual(relaunched.profile.displayName, "Nícolas 西蒙")
    }

    func testInvalidStoredAppearanceFallsBackToSystem() {
        defaults.set("sepia", forKey: ProfileSettings.Keys.appearance)
        let service = SettingsService(defaults: defaults)
        XCTAssertEqual(service.profile.appearance, .system)
    }

    func testAppearancePreferencePersists() {
        let service = SettingsService(defaults: defaults)
        service.setAppearance(.dark)
        XCTAssertEqual(defaults.string(forKey: ProfileSettings.Keys.appearance), "dark")

        let relaunched = SettingsService(defaults: defaults)
        XCTAssertEqual(relaunched.profile.appearance, .dark)
    }

    // MARK: - Legacy home currency

    func testValidLegacyHomeCurrencyIsReusedWithoutReset() {
        defaults.set("IDR", forKey: ProfileSettings.Keys.homeCurrency)

        let service = SettingsService(defaults: defaults)
        XCTAssertEqual(service.profile.homeCurrency?.code, "IDR")
        XCTAssertEqual(defaults.string(forKey: ProfileSettings.Keys.homeCurrency), "IDR")
    }

    func testInvalidStoredCurrencyIsIgnored() {
        for stored in ["", "ZZZ", "dollars"] {
            defaults.set(stored, forKey: ProfileSettings.Keys.homeCurrency)
            let service = SettingsService(defaults: defaults)
            XCTAssertNil(service.profile.homeCurrency, "Expected nil for stored value \(stored)")
        }
    }

    func testUpdatingHomeCurrencyWritesLegacyKey() {
        let service = SettingsService(defaults: defaults)
        service.setHomeCurrency(sgd)
        XCTAssertEqual(defaults.string(forKey: ProfileSettings.Keys.homeCurrency), "SGD")

        let relaunched = SettingsService(defaults: defaults)
        XCTAssertEqual(relaunched.profile.homeCurrency?.code, "SGD")

        service.setHomeCurrency(nil)
        XCTAssertNil(defaults.string(forKey: ProfileSettings.Keys.homeCurrency))
        XCTAssertNil(service.profile.homeCurrency)
    }

    func testSuitesAreIsolated() {
        let otherName = "com.trallet.tests.profile.other.\(UUID().uuidString)"
        let otherDefaults = UserDefaults(suiteName: otherName)!
        defer { otherDefaults.removePersistentDomain(forName: otherName) }

        let first = SettingsService(defaults: defaults)
        let second = SettingsService(defaults: otherDefaults)
        first.setDisplayName("First")
        first.setHomeCurrency(sgd)
        first.setAppearance(.dark)

        XCTAssertEqual(second.profile, .default)
    }

    func testRestoreDefaultsRemovesOnlyOwnedKeys() {
        defaults.set("unrelated-value", forKey: "unrelated.setting")
        defaults.set(true, forKey: ResetJournal.pendingCleanupKey)
        let service = SettingsService(defaults: defaults)
        service.setDisplayName("Nico")
        service.setHomeCurrency(idr)
        service.setAppearance(.dark)

        service.restoreDefaults()

        XCTAssertEqual(service.profile, .default)
        for key in [ProfileSettings.Keys.displayName, ProfileSettings.Keys.homeCurrency, ProfileSettings.Keys.appearance] {
            XCTAssertNil(defaults.object(forKey: key), "Expected \(key) to be removed")
        }
        XCTAssertEqual(defaults.string(forKey: "unrelated.setting"), "unrelated-value")
        XCTAssertTrue(defaults.bool(forKey: ResetJournal.pendingCleanupKey))
    }

    func testObservationNotifiesOnEveryChange() {
        let service = SettingsService(defaults: defaults)
        var observed: [ProfileSettings] = []
        service.observe(owner: self) { profile in
            observed.append(profile)
        }
        service.setDisplayName("Nico")
        service.setAppearance(.light)
        service.setHomeCurrency(sgd)
        service.restoreDefaults()

        XCTAssertEqual(observed.count, 4)
        XCTAssertEqual(observed.first?.displayName, "Nico")
        XCTAssertEqual(observed.last, .default)
    }

    // MARK: - Preference changes leave wallet data untouched

    func testHomeCurrencyChangeDoesNotAlterExistingWalletRecords() throws {
        let draft = WalletDraft(
            name: "Overseas Trip",
            currency: usd,
            openingBalance: Money(minorUnits: 50_000, currency: usd),
            homeCurrency: idr,
            defaultRate: try ExchangeRateSnapshot(homeCurrency: idr, rate: Decimal(string: "0.000062")!, source: .manual, capturedAt: SyntheticData.baseDate)
        )
        let wallet = try repository.createWallet(draft)
        let transaction = try repository.createTransaction(
            TransactionDraft(
                operationID: UUID(),
                walletID: wallet.id,
                kind: .cashExpense,
                amount: Money(minorUnits: 2_500, currency: usd),
                category: "Food",
                date: SyntheticData.baseDate,
                paymentMethod: .cash,
                rateSnapshot: wallet.defaultRate
            )
        )
        try repository.setBudget(id: wallet.id, budget: Money(minorUnits: 40_000, currency: usd))
        let before = try XCTUnwrap(try repository.wallet(id: wallet.id))

        let service = SettingsService(defaults: defaults)
        service.setDisplayName("Nico")
        service.setHomeCurrency(idr)
        service.setHomeCurrency(sgd)

        let after = try XCTUnwrap(try repository.wallet(id: wallet.id))
        XCTAssertEqual(after, before)
        XCTAssertEqual(after.currency.code, "USD")
        XCTAssertEqual(after.homeCurrency?.code, "IDR")
        XCTAssertEqual(after.defaultRate, before.defaultRate)
        XCTAssertEqual(after.summary.totalTripSpend, before.summary.totalTripSpend)
        XCTAssertEqual(after.summary.budgetRemaining, before.summary.budgetRemaining)
        XCTAssertEqual(try repository.transaction(id: transaction.id)?.amount, Money(minorUnits: 2_500, currency: usd))
        XCTAssertEqual(try repository.transaction(id: transaction.id)?.rateSnapshot, wallet.defaultRate)
    }
}
