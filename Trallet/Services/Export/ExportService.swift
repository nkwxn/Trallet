//
//  ExportService.swift
//  Trallet
//
//  Injected wallet CSV export orchestration. Repository snapshots are read on
//  the main actor, then pure CSV encoding and file writing run off-main using
//  immutable values. No exported financial data is logged.
//

import Foundation

struct ExportArtifact: Equatable {
    let fileURL: URL
    let walletID: UUID
    let transactionCount: Int
}

@MainActor
protocol WalletExporting: AnyObject {
    func prepareExport(walletID: UUID) async throws -> ExportArtifact
    func discard(_ artifact: ExportArtifact)
}

@MainActor
final class ExportService: WalletExporting {
    private let walletProvider: (UUID) throws -> WalletSnapshot?
    private let ledgerProvider: (UUID) throws -> [LedgerEntry]
    private let fileStore: ExportFileStore
    private let encoder: (WalletSnapshot, [LedgerEntry]) throws -> Data
    private var activeExportID: UUID?

    init(
        walletProvider: @escaping (UUID) throws -> WalletSnapshot?,
        ledgerProvider: @escaping (UUID) throws -> [LedgerEntry],
        fileStore: ExportFileStore = ExportFileStore(),
        encoder: @escaping (WalletSnapshot, [LedgerEntry]) throws -> Data = {
            try WalletCSVExporter.data(wallet: $0, entries: $1)
        }
    ) {
        self.walletProvider = walletProvider
        self.ledgerProvider = ledgerProvider
        self.fileStore = fileStore
        self.encoder = encoder
    }

    func prepareExport(walletID: UUID) async throws -> ExportArtifact {
        guard activeExportID == nil else { throw ExportError.alreadyInProgress }
        let operationID = UUID()
        activeExportID = operationID
        defer {
            if activeExportID == operationID {
                activeExportID = nil
            }
        }

        let wallet: WalletSnapshot
        let entries: [LedgerEntry]
        do {
            guard let fetched = try walletProvider(walletID), fetched.id == walletID else {
                throw ExportError.walletUnavailable
            }
            wallet = fetched
            entries = try ledgerProvider(walletID)
        } catch let error as ExportError {
            throw error
        } catch {
            throw ExportError.repositoryFailure
        }

        let fileStore = self.fileStore
        let encoder = self.encoder
        do {
            return try await Task.detached(priority: .userInitiated) {
                let data = try encoder(wallet, entries)
                let fileURL = try fileStore.writeCSV(data: data, walletName: wallet.name)
                return ExportArtifact(
                    fileURL: fileURL,
                    walletID: wallet.id,
                    transactionCount: entries.count
                )
            }.value
        } catch let error as ExportError {
            throw error
        } catch {
            throw ExportError.encodingFailed
        }
    }

    func discard(_ artifact: ExportArtifact) {
        fileStore.remove(artifact.fileURL)
    }

    @discardableResult
    func cleanupAllExports() -> Int {
        fileStore.cleanupAll()
    }

    @discardableResult
    func cleanupStaleExports(olderThan age: TimeInterval) -> Int {
        fileStore.cleanupStale(olderThan: age)
    }
}
