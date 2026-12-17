//
//  PersistentStoreController.swift
//  Trallet
//
//  Store lifecycle: pre-migration backup, lightweight migration, one-time
//  backfill and recoverable storage states. Never deletes or recreates a store.
//

import CoreData
import Foundation

enum StorageIssue: Equatable {
    case storeUnavailable
    case migrationFailed
    case backfillValidationFailed
    case backfillFailed
    case storageFull
    case deviceLocked
    case unknown
}

enum StorageState: Equatable {
    case ready
    case unavailable(StorageIssue)
    case readOnly(StorageIssue)

    var isReady: Bool { self == .ready }

    var title: String {
        switch self {
        case .ready:
            return ""
        case .unavailable:
            return "Can't Open Your Data"
        case .readOnly:
            return "Your Data Needs Attention"
        }
    }

    /// User-facing copy that never reveals implementation details.
    var message: String {
        switch self {
        case .ready:
            return ""
        case .unavailable(.deviceLocked):
            return "Unlock your device and try again. Your saved data is untouched."
        case .unavailable(.storageFull):
            return "Your device is out of storage space. Free up some space and try again. Your saved data is untouched."
        case .unavailable(.migrationFailed):
            return "Trallet couldn't prepare your saved data for this version. Nothing was deleted. Please try again."
        case .unavailable:
            return "Trallet couldn't open your saved data. Nothing was deleted. Please try again."
        case .readOnly:
            return "Trallet protected your saved data because it couldn't be read with full confidence. Nothing was deleted. Please try again or contact support."
        }
    }
}

final class PersistentStoreController {
    let container: NSPersistentContainer
    private(set) var state: StorageState = .unavailable(.unknown)
    private(set) var lastReport: MigrationReport?
    private var didBootstrap = false

    private let storeURLOverride: URL?

    init(name: String = "Trallet", storeURLOverride: URL? = nil) {
        self.storeURLOverride = storeURLOverride
        container = NSPersistentContainer(name: name)
        if let url = storeURLOverride {
            let description = NSPersistentStoreDescription(url: url)
            description.type = NSSQLiteStoreType
            container.persistentStoreDescriptions = [description]
        }
    }

    @discardableResult
    func bootstrap() -> StorageState {
        guard !didBootstrap else { return state }
        didBootstrap = true
        state = Self.load(container: container, storeURLOverride: storeURLOverride, lastReport: &lastReport)
        return state
    }

    // MARK: - Loading

    private static func load(
        container: NSPersistentContainer,
        storeURLOverride: URL?,
        lastReport: inout MigrationReport?
    ) -> StorageState {
        guard let description = container.persistentStoreDescriptions.first else {
            return .unavailable(.storeUnavailable)
        }
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        description.setOption(
            FileProtectionType.completeUntilFirstUserAuthentication as NSObject,
            forKey: NSPersistentStoreFileProtectionKey
        )
        container.persistentStoreDescriptions = [description]

        guard let storeURL = description.url else {
            return .unavailable(.storeUnavailable)
        }

        switch StoreMigrator.compatibility(ofStoreAt: storeURL, currentModel: container.managedObjectModel) {
        case .fresh, .current:
            break
        case .unreadable:
            AppLog.persistence.error("Store metadata unreadable; store left untouched")
            return .unavailable(.storeUnavailable)
        case .legacy:
            guard let legacyModel = StoreMigrator.legacyModel() else {
                AppLog.persistence.error("Legacy model unavailable for pre-migration backup")
                return .unavailable(.migrationFailed)
            }
            do {
                let backupDirectory = backupDirectory(for: storeURL, override: storeURLOverride)
                let backupURL = backupDirectory.appendingPathComponent("pre-migration.sqlite")
                try StoreMigrator.backupLegacyStore(from: storeURL, to: backupURL, legacyModel: legacyModel)
                AppLog.persistence.info("Pre-migration backup written")
            } catch {
                AppLog.persistence.error("Pre-migration backup failed: \(String(describing: type(of: error)))")
                return .unavailable(.migrationFailed)
            }
        }

        var loadError: Error?
        container.loadPersistentStores { _, error in
            loadError = error
        }
        if let error = loadError {
            AppLog.persistence.error("Persistent store load failed: \(String(describing: type(of: error)))")
            return .unavailable(map(error))
        }
        guard !container.persistentStoreCoordinator.persistentStores.isEmpty else {
            AppLog.persistence.error("No persistent stores loaded")
            return .unavailable(.storeUnavailable)
        }

        container.viewContext.automaticallyMergesChangesFromParent = true

        do {
            if let report = try StoreBackfiller.runIfNeeded(container: container) {
                lastReport = report
                AppLog.persistence.info(
                    "Backfill finished: wallets \(report.walletCount, privacy: .public), transactions \(report.transactionCount, privacy: .public), precision-loss \(report.precisionLossCount, privacy: .public), anomalies \(report.anomalyCount, privacy: .public)"
                )
            }
        } catch BackfillError.validationFailed {
            AppLog.persistence.error("Backfill validation failed; entering read-only state")
            return .readOnly(.backfillValidationFailed)
        } catch {
            AppLog.persistence.error("Backfill failed: \(String(describing: type(of: error)))")
            return .readOnly(.backfillFailed)
        }

        return .ready
    }

    private static func backupDirectory(for storeURL: URL, override: URL?) -> URL {
        if override != nil {
            return backupDirectory(forStoreAt: storeURL)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? storeURL.deletingLastPathComponent()
        return base.appendingPathComponent("TralletBackup", isDirectory: true)
    }

    /// Location of the pre-migration backup for a store. Used by store loading
    /// and by the reset cleanup contract.
    static func backupDirectory(forStoreAt storeURL: URL) -> URL {
        storeURL.deletingLastPathComponent().appendingPathComponent("TralletBackup", isDirectory: true)
    }

    private static func map(_ error: Error) -> StorageIssue {
        let nsError = error as NSError
        guard nsError.domain == NSCocoaErrorDomain else { return .unknown }
        switch nsError.code {
        case NSPersistentStoreIncompatibleVersionHashError,
             NSMigrationError,
             NSMigrationCancelledError,
             NSMigrationMissingSourceModelError,
             NSMigrationMissingMappingModelError:
            return .migrationFailed
        case NSFileWriteOutOfSpaceError:
            return .storageFull
        case NSFileReadNoPermissionError:
            return .deviceLocked
        default:
            // Data protection failure code not exposed as a Swift constant
            // (NSPersistentStoreInaccessibleDueToProtectionError).
            if nsError.code == 134_080 { return .deviceLocked }
            return .unknown
        }
    }
}
