//
//  AppEnvironment.swift
//  Trallet
//
//  Explicit composition root for Phase 3 services. Owned by AppDelegate and
//  injected into SwiftUI features and UIKit controllers; no global singleton.
//

import CoreData
import Foundation

@MainActor
final class AppEnvironment {
    let settings: SettingsService
    let dataReset: DataResetService

    init(
        storeControllerProvider: @escaping () -> PersistentStoreController?,
        settingsDefaults: UserDefaults
    ) {
        let settings = SettingsService(defaults: settingsDefaults)
        self.settings = settings
        self.dataReset = DataResetService(
            ledgerStoreProvider: {
                guard let controller = storeControllerProvider(), controller.state.isReady else { return nil }
                return CoreDataLedgerRepository(context: controller.container.viewContext)
            },
            settings: settings,
            journal: ResetJournal(defaults: settingsDefaults),
            fileCleanup: {
                guard let controller = storeControllerProvider(), controller.state.isReady else { return 0 }
                let storeURL = controller.container.persistentStoreCoordinator.persistentStores.first?.url
                return AppOwnedFileCleanup.removeFinancialBackups(forStoreAt: storeURL)
            }
        )
    }
}
