//
//  AppDelegate.swift
//  Trallet
//
//  Created by Nicholas on 28/04/21.
//

import UIKit
import CoreData

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    private(set) var storeController = PersistentStoreController(
        storeURLOverride: AppDelegate.debugStoreURLOverride()
    )

    /// Explicit composition root for Phase 3 services. Settings are read before
    /// the first scene connects so appearance is applied from launch.
    private(set) lazy var environment = AppEnvironment(
        storeControllerProvider: { [weak self] in self?.storeController },
        settingsDefaults: AppDelegate.settingsDefaults()
    )

    private lazy var bootstrapOnce: Void = {
        let state = storeController.bootstrap()
        _ = environment.export.cleanupAllExports()
        #if DEBUG
        if state.isReady {
            seedUITestData(in: storeController.container)
        }
        #endif
        if state.isReady {
            environment.dataReset.resumePendingCleanupIfNeeded()
        }
        AppLog.persistence.info("Storage state: \(String(describing: state), privacy: .public)")
    }()

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        PerformanceSignposts.beginLaunchToList()
        _ = bootstrapOnce
        return true
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
    }

    // MARK: - Core Data stack

    var persistentContainer: NSPersistentContainer {
        _ = bootstrapOnce
        return storeController.container
    }

    var storageState: StorageState {
        _ = bootstrapOnce
        return storeController.state
    }

    /// Safely retries storage initialization with a fresh controller. The
    /// existing store files are never deleted or recreated.
    func retryStorage() -> StorageState {
        storeController = PersistentStoreController(storeURLOverride: AppDelegate.debugStoreURLOverride())
        let state = storeController.bootstrap()
        #if DEBUG
        if state.isReady {
            seedUITestData(in: storeController.container)
        }
        #endif
        return state
    }

    static func debugStoreURLOverride() -> URL? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let storePathIndex = arguments.firstIndex(of: "-uitest-store-path"),
           storePathIndex + 1 < arguments.count {
            // UI tests pass a unique path from the test runner. Physical
            // devices cannot write into the runner's sandbox, so keep the
            // unique filename but place the store in the app's own temporary
            // directory. The default store is never opened while this
            // override is present.
            let filename = URL(fileURLWithPath: arguments[storePathIndex + 1]).lastPathComponent
            if !filename.isEmpty {
                return FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            }
        }
        #endif
        return nil
    }

    /// UserDefaults domain for preferences. UI tests pass an isolated suite so
    /// the simulator's real preferences are never touched. The suite starts
    /// empty unless `-uitest-keep-defaults` asks to keep persisted values.
    static func settingsDefaults() -> UserDefaults {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let suiteIndex = arguments.firstIndex(of: "-uitest-defaults-suite"),
           suiteIndex + 1 < arguments.count {
            let suiteName = arguments[suiteIndex + 1]
            if let defaults = UserDefaults(suiteName: suiteName) {
                if !arguments.contains("-uitest-keep-defaults") {
                    defaults.removePersistentDomain(forName: suiteName)
                }
                return defaults
            }
        }
        #endif
        return .standard
    }

    #if DEBUG
    private func seedUITestData(in container: NSPersistentContainer) {
        let arguments = ProcessInfo.processInfo.arguments
        let seedBasic = arguments.contains("-uitest-seed")
        let seedAudit = arguments.contains("-uitest-seed-audit")
        let seedPhase4Focused = arguments.contains("-uitest-seed-phase4-focused")
        let seedPhase4 = arguments.contains("-uitest-seed-phase4") || seedPhase4Focused
        let seedPerformance = arguments.contains("-uitest-seed-perf-1000")
        let seedDuo = arguments.contains("-uitest-seed-duo")
        guard seedBasic || seedAudit || seedPhase4 || seedPerformance || seedDuo else { return }
        let context = container.viewContext
        let walletRequest = NSFetchRequest<Wallet>(entityName: "Wallet")
        guard let walletCount = try? context.count(for: walletRequest), walletCount == 0 else { return }

        if seedPerformance {
            seedPerformanceData(in: context)
            return
        }

        if seedDuo {
            seedDuoData(in: context)
            return
        }

        if seedPhase4 {
            seedPhase4Data(in: context, focusedOnly: seedPhase4Focused)
            return
        }

        let helper = CoreDataHelper(context: context)
        if seedBasic {
            helper.createNewWallet(thumbBackground: .systemOrange, thumbText: "UI", name: "UITest Trip", baseCurrency: "USD", baseCash: 500)
            guard let wallet = helper.walletsArray.last else { return }
            helper.createTransaction(wallet, for: .expense, category: "Food", date: Date(timeIntervalSince1970: 1_700_000_000), amount: 25, paymentMethod: .cash)
        }
        if seedAudit {
            helper.createNewWallet(thumbBackground: .systemOrange, thumbText: "AU", name: "Audit Trip", baseCurrency: "USD", baseCash: 500)
            guard let wallet = helper.walletsArray.last else { return }
            helper.createTransaction(wallet, for: .expense, category: "Food", date: Date(timeIntervalSince1970: 1_700_000_000), amount: 25, paymentMethod: .cash)
            helper.createTransaction(wallet, for: .expense, category: "Transport", date: Date(timeIntervalSince1970: 1_700_086_400), amount: 10, paymentMethod: .cash)
            helper.createTransaction(wallet, for: .income, category: "Top up", date: Date(timeIntervalSince1970: 1_700_086_400), amount: 100, paymentMethod: .cash)
        }
    }

    private func seedPerformanceData(in context: NSManagedObjectContext) {
        guard let usd = CurrencyMetadata(code: "USD") else { return }
        let repository = CoreDataLedgerRepository(context: context)
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        guard let wallet = try? repository.createWallet(WalletDraft(
            name: "Benchmark Trip",
            currency: usd,
            openingBalance: Money(minorUnits: 500_000, currency: usd),
            thumbText: "BT",
            createdAt: baseDate
        )) else { return }
        let categories = ["Food & drinks", "Transport", "Accommodation", "Shopping", "Activities", "Other"]
        let attachment = AttachmentDraft(
            data: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
            mimeType: "image/png",
            capturedAt: baseDate
        )
        for index in 0..<1_000 {
            let kind: TransactionKind = index % 7 == 0 ? .cardExpense : .cashExpense
            let date = baseDate.addingTimeInterval(Double(index % 45) * 86_400 + Double(index % 86_400))
            let hasAttachment = index % 25 == 0
            _ = try? repository.createTransaction(TransactionDraft(
                walletID: wallet.id,
                kind: kind,
                amount: Money(minorUnits: Int64(1_250 + (index % 900)), currency: usd),
                category: categories[index % categories.count],
                date: date,
                paymentMethod: PaymentMethod.forKind(kind),
                notes: index % 3 == 0 ? "Synthetic benchmark note \(index)" : nil,
                attachments: hasAttachment ? [attachment] : [],
                replacesAttachments: hasAttachment
            ))
        }
    }

    private func seedDuoData(in context: NSManagedObjectContext) {
        guard let usd = CurrencyMetadata(code: "USD") else { return }
        let repository = CoreDataLedgerRepository(context: context)
        let today = Calendar.current.startOfDay(for: Date())
        let day1 = today.addingTimeInterval(-86_400)
        let day2 = today
        let receiptData = syntheticReceiptPNG()
        guard let wallet = try? repository.createWallet(WalletDraft(
            name: "Duo Trip",
            currency: usd,
            openingBalance: Money(minorUnits: 50_000, currency: usd),
            thumbText: "DU",
            createdAt: day1
        )) else { return }
        do {
            _ = try repository.createTransaction(TransactionDraft(
                walletID: wallet.id,
                kind: .topUp,
                amount: Money(minorUnits: 10_000, currency: usd),
                category: "Top up",
                date: day1,
                paymentMethod: PaymentMethod.forKind(.topUp)
            ))
            _ = try repository.createTransaction(TransactionDraft(
                walletID: wallet.id,
                kind: .cashExpense,
                amount: Money(minorUnits: 7_500, currency: usd),
                category: "Food",
                date: day1,
                paymentMethod: PaymentMethod.forKind(.cashExpense),
                notes: "Synthetic lunch",
                attachments: [
                    AttachmentDraft(
                        data: receiptData,
                        mimeType: "image/png",
                        capturedAt: day1
                    )
                ],
                replacesAttachments: true
            ))
            _ = try repository.createTransaction(TransactionDraft(
                walletID: wallet.id,
                kind: .cardExpense,
                amount: Money(minorUnits: 5_000, currency: usd),
                category: "Transport",
                date: day2,
                paymentMethod: PaymentMethod.forKind(.cardExpense),
                notes: "Synthetic train"
            ))
            try repository.setBudget(id: wallet.id, budget: Money(minorUnits: 40_000, currency: usd))
        } catch {
            AppLog.persistence.error("Duo UI test seed failed: \(String(describing: type(of: error)))")
        }
    }

    private func syntheticReceiptPNG() -> Data {
        let size = CGSize(width: 600, height: 800)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 0.90, green: 0.36, blue: 0.17, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 0, width: size.width, height: 140))
            let title = NSAttributedString(
                string: "SYNTHETIC RECEIPT",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 44, weight: .bold),
                    .foregroundColor: UIColor.white
                ]
            )
            title.draw(at: CGPoint(x: 40, y: 46))
            let body = NSAttributedString(
                string: "Duo Cafe\nLunch  USD 75.00\nThank you",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 34, weight: .medium),
                    .foregroundColor: UIColor.darkGray
                ]
            )
            body.draw(in: CGRect(x: 40, y: 190, width: size.width - 80, height: 300))
        }
        return image.pngData() ?? Data()
    }

    private func seedPhase4Data(in context: NSManagedObjectContext, focusedOnly: Bool) {
        guard let usd = CurrencyMetadata(code: "USD"),
              let eur = CurrencyMetadata(code: "EUR") else { return }
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = day1.addingTimeInterval(86_400)
        let repository = CoreDataLedgerRepository(context: context)

        func money(_ minorUnits: Int64) -> Money {
            Money(minorUnits: minorUnits, currency: usd)
        }

        func addTransaction(
            walletID: UUID,
            kind: TransactionKind,
            minorUnits: Int64,
            category: String,
            date: Date?,
            notes: String? = nil,
            rateSnapshot: ExchangeRateSnapshot? = nil
        ) {
            _ = try? repository.createTransaction(TransactionDraft(
                walletID: walletID,
                kind: kind,
                amount: money(minorUnits),
                category: category,
                date: date,
                paymentMethod: PaymentMethod.forKind(kind),
                notes: notes,
                rateSnapshot: rateSnapshot
            ))
        }

        do {
            let insights = try repository.createWallet(WalletDraft(
                name: "Insights Trip",
                currency: usd,
                openingBalance: money(50_000),
                thumbText: "IN",
                createdAt: day1
            ))
            addTransaction(walletID: insights.id, kind: .topUp, minorUnits: 10_000, category: "Top up", date: day1)
            addTransaction(walletID: insights.id, kind: .cashExpense, minorUnits: 7_500, category: "Food", date: day1)
            addTransaction(walletID: insights.id, kind: .cardExpense, minorUnits: 5_000, category: "Transport", date: day2)
            if focusedOnly { return }

            let funding = try repository.createWallet(WalletDraft(
                name: "Funding Only",
                currency: usd,
                openingBalance: money(25_000),
                thumbText: "FU",
                createdAt: day1.addingTimeInterval(1)
            ))
            addTransaction(walletID: funding.id, kind: .topUp, minorUnits: 5_000, category: "Top up", date: day1)

            let archived = try repository.createWallet(WalletDraft(
                name: "Archived Insights",
                currency: usd,
                openingBalance: money(30_000),
                thumbText: "AR",
                createdAt: day1.addingTimeInterval(2)
            ))
            addTransaction(
                walletID: archived.id,
                kind: .cashExpense,
                minorUnits: 4_200,
                category: "Custom Category With A Very Long Name For Wrapping",
                date: day1
            )
            try repository.setArchived(id: archived.id, at: day2)

            let unknown = try repository.createWallet(WalletDraft(
                name: "Unknown Dates",
                currency: usd,
                openingBalance: money(10_000),
                thumbText: "UN",
                createdAt: day1.addingTimeInterval(3)
            ))
            addTransaction(walletID: unknown.id, kind: .cashExpense, minorUnits: 1_000, category: "Food", date: day1)
            addTransaction(walletID: unknown.id, kind: .cashExpense, minorUnits: 700, category: "Legacy", date: nil)

            let partialRate = try ExchangeRateSnapshot(
                homeCurrency: eur,
                rate: Decimal(string: "0.9", locale: Locale(identifier: "en_US_POSIX"))!,
                source: .manual,
                capturedAt: day1
            )
            let partial = try repository.createWallet(WalletDraft(
                name: "Partial Home",
                currency: usd,
                openingBalance: money(50_000),
                homeCurrency: eur,
                defaultRate: partialRate,
                thumbText: "PA",
                createdAt: day1.addingTimeInterval(4)
            ))
            addTransaction(walletID: partial.id, kind: .cashExpense, minorUnits: 2_500, category: "Food", date: day1, rateSnapshot: partialRate)
            addTransaction(walletID: partial.id, kind: .cardExpense, minorUnits: 1_500, category: "Transport", date: day2)

            let missingRates = try repository.createWallet(WalletDraft(
                name: "Missing Rates",
                currency: usd,
                openingBalance: money(10_000),
                homeCurrency: eur,
                defaultRate: partialRate,
                thumbText: "MI",
                createdAt: day1.addingTimeInterval(5)
            ))
            addTransaction(walletID: missingRates.id, kind: .cashExpense, minorUnits: 1_200, category: "Food", date: day1)
        } catch {
            AppLog.persistence.error("Phase 4 UI test seed failed: \(String(describing: type(of: error)))")
        }
    }
    #endif

    // MARK: - Core Data Saving support

    func saveContext() {
        let context = persistentContainer.viewContext
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            AppLog.persistence.error("Background save failed: \(String(describing: type(of: error)))")
        }
    }
}
