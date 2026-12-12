//
//  StoreMigrator.swift
//  Trallet
//
//  Pre-migration backup via supported Core Data APIs. The original store file
//  is never deleted, reset or recreated.
//

import CoreData
import Foundation

enum StoreMigrator {
    static let backfillFlagKey = "com.nkwxn.trallet.backfill.v1"
    static let mediaFlagKey = "com.nkwxn.trallet.mediaMigration.v1"
    static let legacyModelVersionName = "Trallet"

    /// Marker file written only after a successful, validated backfill save.
    /// Combined with the "fill only nil" rule this makes the pass idempotent
    /// and self-healing if the marker is lost.
    static func backfillMarkerURL(forStoreAt url: URL) -> URL {
        url.appendingPathExtension("backfill-v1")
    }

    static func mediaMarkerURL(forStoreAt url: URL) -> URL {
        url.appendingPathExtension("media-v1")
    }

    /// The preserved legacy model version compiled inside `Trallet.momd`.
    static func legacyModel(bundle: Bundle = .main) -> NSManagedObjectModel? {
        guard let momdURL = bundle.url(forResource: "Trallet", withExtension: "momd") else {
            return nil
        }
        let momURL = momdURL.appendingPathComponent("\(legacyModelVersionName).mom")
        guard FileManager.default.fileExists(atPath: momURL.path) else { return nil }
        return NSManagedObjectModel(contentsOf: momURL)
    }

    enum Compatibility {
        /// The store does not exist yet; nothing to back up.
        case fresh
        /// The store matches the current model.
        case current
        /// The store is at the legacy version and requires migration.
        case legacy
        /// Metadata could not be read; do not touch the store.
        case unreadable
    }

    static func compatibility(ofStoreAt url: URL, currentModel: NSManagedObjectModel) -> Compatibility {
        guard FileManager.default.fileExists(atPath: url.path) else { return .fresh }
        guard let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(
            ofType: NSSQLiteStoreType,
            at: url,
            options: nil
        ) else {
            return .unreadable
        }
        return currentModel.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata) ? .current : .legacy
    }

    /// Copies the legacy store to `backupURL` through a read-only coordinator and
    /// `migratePersistentStore`, which produces a consistent copy (including WAL
    /// checkpointing) without modifying the original file.
    static func backupLegacyStore(
        from storeURL: URL,
        to backupURL: URL,
        legacyModel: NSManagedObjectModel
    ) throws {
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: legacyModel)
        let store = try coordinator.addPersistentStore(
            ofType: NSSQLiteStoreType,
            configurationName: nil,
            at: storeURL,
            options: [NSReadOnlyPersistentStoreOption: true]
        )

        let fileManager = FileManager.default
        let directory = backupURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        for suffix in ["", "-wal", "-shm"] {
            let stale = URL(fileURLWithPath: backupURL.path + suffix)
            if fileManager.fileExists(atPath: stale.path) {
                try fileManager.removeItem(at: stale)
            }
        }

        try coordinator.migratePersistentStore(
            store,
            to: backupURL,
            options: [NSPersistentStoreFileProtectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            withType: NSSQLiteStoreType
        )
    }
}
