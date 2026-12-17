//
//  ExportFileStore.swift
//  Trallet
//
//  Owns the dedicated, protected temporary directory used for CSV share
//  staging. Cleanup is scoped strictly to this directory so previously shared
//  files and unrelated user files are never deleted.
//

import Foundation

struct ExportFileStore {
    let directoryURL: URL
    private let fileManager: FileManager
    private let now: () -> Date

    static var defaultDirectoryURL: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("TralletExports", isDirectory: true)
    }

    init(
        directoryURL: URL = ExportFileStore.defaultDirectoryURL,
        fileManager: FileManager = .default,
        now: @escaping () -> Date = { Date() }
    ) {
        self.directoryURL = directoryURL.standardizedFileURL
        self.fileManager = fileManager
        self.now = now
    }

    @discardableResult
    func writeCSV(data: Data, walletName: String) throws -> URL {
        do {
            try ensureDirectory()
        } catch {
            throw ExportError.fileCreationFailed
        }
        let fileURL = directoryURL.appendingPathComponent(makeFileName(walletName: walletName))
        do {
            try data.write(to: fileURL, options: [.atomic])
            try fileManager.setAttributes(
                [
                    .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication,
                    .posixPermissions: 0o600
                ],
                ofItemAtPath: fileURL.path
            )
            return fileURL
        } catch {
            try? fileManager.removeItem(at: fileURL)
            throw ExportError.fileCreationFailed
        }
    }

    func remove(_ fileURL: URL) {
        guard isOwned(fileURL) else { return }
        try? fileManager.removeItem(at: fileURL)
    }

    /// Deletes every item inside the staging directory. Used at cold launch
    /// and by Reset All Data to recover from interrupted export sessions.
    @discardableResult
    func cleanupAll() -> Int {
        cleanup(olderThan: nil)
    }

    /// Deletes items modified at or before the cutoff.
    @discardableResult
    func cleanupStale(olderThan age: TimeInterval) -> Int {
        cleanup(olderThan: now().addingTimeInterval(-max(0, age)))
    }

    /// Cleans the staging directory and reports how many items remain, matching
    /// `DataResetService`'s leftover-count contract.
    func cleanupAllAndCountLeftovers() -> Int {
        _ = cleanupAll()
        guard fileManager.fileExists(atPath: directoryURL.path) else { return 0 }
        return (try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil,
            options: []
        ))?.count ?? 1
    }

    // MARK: - Directory and naming

    private func ensureDirectory() throws {
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: directoryURL.path, isDirectory: &isDirectory) {
            guard isDirectory.boolValue else { throw ExportError.fileCreationFailed }
        } else {
            try fileManager.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
        }
        try fileManager.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: directoryURL.path
        )
    }

    private func makeFileName(walletName: String) -> String {
        let collapsed = walletName.unicodeScalars.map { scalar -> String in
            CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "-"
        }.joined()
        let components = collapsed.split(separator: "-").map(String.init).filter { !$0.isEmpty }
        let slug = String(components.joined(separator: "-").prefix(40))
        let base = slug.isEmpty ? "Wallet" : slug

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let timestamp = formatter.string(from: now())
        let suffix = String(UUID().uuidString.prefix(8))
        return "Trallet-\(base)-\(timestamp)-\(suffix).csv"
    }

    private func isOwned(_ fileURL: URL) -> Bool {
        let standardized = fileURL.standardizedFileURL
        let parent = standardized.deletingLastPathComponent()
        return parent.path == directoryURL.path && standardized.path != directoryURL.path
    }

    private func cleanup(olderThan cutoff: Date?) -> Int {
        guard fileManager.fileExists(atPath: directoryURL.path) else { return 0 }
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey, .isSymbolicLinkKey]
        guard let items = try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: keys,
            options: []
        ) else {
            return 0
        }

        var removed = 0
        for item in items {
            guard isOwned(item) else { continue }
            if let cutoff = cutoff {
                let values = try? item.resourceValues(forKeys: [.contentModificationDateKey])
                guard let modified = values?.contentModificationDate, modified <= cutoff else {
                    continue
                }
            }
            do {
                try fileManager.removeItem(at: item)
                removed += 1
            } catch {
                // Leave remaining files for the next cleanup attempt.
            }
        }
        return removed
    }
}
