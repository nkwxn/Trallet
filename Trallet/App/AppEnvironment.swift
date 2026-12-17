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
    let export: ExportService
    let exportFileStore: ExportFileStore

    init(
        storeControllerProvider: @escaping () -> PersistentStoreController?,
        settingsDefaults: UserDefaults,
        exportFileStore: ExportFileStore = ExportFileStore()
    ) {
        let settings = SettingsService(defaults: settingsDefaults)
        let exportFileStore = exportFileStore
        self.settings = settings
        self.exportFileStore = exportFileStore
        self.export = ExportService(
            walletProvider: { walletID in
                guard let controller = storeControllerProvider(), controller.state.isReady else { return nil }
                return try CoreDataLedgerRepository(context: controller.container.viewContext)
                    .wallet(id: walletID)
            },
            ledgerProvider: { walletID in
                guard let controller = storeControllerProvider(), controller.state.isReady else {
                    throw RepositoryError.storage
                }
                return try CoreDataLedgerRepository(context: controller.container.viewContext)
                    .ledger(forWallet: walletID)
            },
            fileStore: exportFileStore
        )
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
                let backupLeftovers = AppOwnedFileCleanup.removeFinancialBackups(forStoreAt: storeURL)
                let exportLeftovers = exportFileStore.cleanupAllAndCountLeftovers()
                return backupLeftovers + exportLeftovers
            }
        )
    }
}
