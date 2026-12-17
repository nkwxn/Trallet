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
            return URL(fileURLWithPath: arguments[storePathIndex + 1])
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
        guard seedBasic || seedAudit else { return }
        let context = container.viewContext
        let walletRequest = NSFetchRequest<Wallet>(entityName: "Wallet")
        guard let walletCount = try? context.count(for: walletRequest), walletCount == 0 else { return }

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
