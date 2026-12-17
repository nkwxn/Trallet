//
//  DataResetService.swift
//  Trallet
//
//  Coordinates Reset All Data across Core Data, app-owned files and local
//  preferences. These stores cannot share one transaction, so the service
//  records progress in a journal and reports partial outcomes honestly.
//

import Foundation
import Observation

enum DataResetOutcome: Equatable {
    case completed
    /// Financial records were removed. Cleanup of app-owned files is unfinished;
    /// running the reset again finishes it safely.
    case completedWithWarnings(pendingCleanupCount: Int)
}

enum DataResetError: Error, Equatable {
    case alreadyInProgress
    case storageUnavailable
    /// Nothing was deleted; financial records and preferences are untouched.
    case ledgerDeletionFailed
    /// The deletion was saved but some records remain. Retry is safe.
    case verificationFailed
}

/// Journal marking that the financial deletion committed and cleanup is pending.
/// Kept in the same injected defaults domain as the preferences (never the
/// standard domain in tests).
struct ResetJournal {
    static let pendingCleanupKey = "reset.cleanupPending"
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var hasPendingCleanup: Bool {
        defaults.bool(forKey: Self.pendingCleanupKey)
    }

    func markCleanupPending() {
        defaults.set(true, forKey: Self.pendingCleanupKey)
    }

    func clear() {
        defaults.removeObject(forKey: Self.pendingCleanupKey)
    }
}

@MainActor
@Observable
final class DataResetService {
    private let ledgerStoreProvider: () -> LedgerStoreResetting?
    private let settings: SettingsService
    private let journal: ResetJournal
    /// Removes app-owned financial files (for example the pre-migration
    /// backup) and returns how many leftover items remain (0 on success).
    private let fileCleanup: () -> Int

    private(set) var isResetting = false

    init(
        ledgerStoreProvider: @escaping () -> LedgerStoreResetting?,
        settings: SettingsService,
        journal: ResetJournal,
        fileCleanup: @escaping () -> Int
    ) {
        self.ledgerStoreProvider = ledgerStoreProvider
        self.settings = settings
        self.journal = journal
        self.fileCleanup = fileCleanup
    }

    /// Performs the user-confirmed reset. Safe to call again after partial,
    /// failed or interrupted runs. Never touches previously shared exports or
    /// OS backups.
    func resetAllData() throws -> DataResetOutcome {
        guard !isResetting else { throw DataResetError.alreadyInProgress }
        guard let store = ledgerStoreProvider() else { throw DataResetError.storageUnavailable }
        isResetting = true
        defer { isResetting = false }

        do {
            try store.deleteAllLedgerData()
        } catch LedgerResetError.incomplete {
            // The deletion was committed, so preferences and file cleanup may
            // proceed, but the outcome is reported as a failure with retry.
            journal.markCleanupPending()
            settings.restoreDefaults()
            _ = fileCleanup()
            throw DataResetError.verificationFailed
        } catch {
            AppLog.persistence.error("Data reset failed at ledger deletion")
            throw DataResetError.ledgerDeletionFailed
        }

        journal.markCleanupPending()
        settings.restoreDefaults()

        let leftovers = fileCleanup()
        if leftovers > 0 {
            return .completedWithWarnings(pendingCleanupCount: leftovers)
        }
        journal.clear()
        return .completed
    }

    /// Continues cleanup after an interrupted reset. Only runs when the
    /// financial deletion had already committed; it never deletes ledger data
    /// by itself, so interrupted pre-commit resets leave records untouched.
    @discardableResult
    func resumePendingCleanupIfNeeded() -> Bool {
        guard !isResetting, journal.hasPendingCleanup else { return false }
        settings.restoreDefaults()
        if fileCleanup() > 0 { return false }
        journal.clear()
        return true
    }
}

/// App-owned files that belong to the reset contract.
enum AppOwnedFileCleanup {
    /// Removes the pre-migration backup directory that may hold a copy of
    /// financial records. Returns the number of leftover entries (0 when done).
    static func removeFinancialBackups(forStoreAt storeURL: URL?) -> Int {
        guard let storeURL = storeURL else { return 0 }
        let directory = PersistentStoreController.backupDirectory(forStoreAt: storeURL)
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: directory.path) else { return 0 }
        do {
            try fileManager.removeItem(at: directory)
            return fileManager.fileExists(atPath: directory.path) ? 1 : 0
        } catch {
            AppLog.persistence.error("Reset cleanup failed: \(String(describing: type(of: error)))")
            let remaining = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))?.count ?? 0
            return max(1, remaining)
        }
    }
}
