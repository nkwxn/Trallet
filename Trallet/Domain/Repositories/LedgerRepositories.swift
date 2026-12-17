//
//  LedgerRepositories.swift
//  Trallet
//
//  Repository boundaries shared by UIKit and future SwiftUI features.
//  Foundation-only protocols; implementations live in the data layer.
//

import Foundation

enum ValidationCode: String, Equatable {
    case emptyName
    case unsupportedCurrency
    case negativeOpeningBalance
    case nonPositiveAmount
    case amountCurrencyMismatch
    case invalidPaymentMethod
    case emptyCategory
    case attachmentLimitExceeded
    case attachmentTooLarge
    case invalidRate
}

enum RepositoryError: Error, Equatable {
    case validation(ValidationCode)
    case notFound
    case archivedReadOnly
    case protectedEntry
    case duplicateInFlight
    case storage
}

protocol WalletRepositoryProtocol {
    func createWallet(_ draft: WalletDraft) throws -> WalletSnapshot
    func wallet(id: UUID) throws -> WalletSnapshot?
    func wallets() throws -> [WalletSnapshot]
    func updateWallet(id: UUID, metadata: WalletMetadataUpdate) throws
    func deleteWallet(id: UUID, operationID: UUID) throws
    func setBudget(id: UUID, budget: Money?) throws
    func setArchived(id: UUID, at date: Date?) throws
}

enum LedgerResetError: Error, Equatable {
    /// Nothing was committed; the context was rolled back.
    case storage
    /// The deletion was saved but records remain. Retrying is safe.
    case incomplete
}

/// Deletes every wallet, transaction and attachment in one persistent-store
/// operation. Implementations must roll back on failure.
protocol LedgerStoreResetting: AnyObject {
    func deleteAllLedgerData() throws
}

protocol TransactionRepositoryProtocol {
    func createTransaction(_ draft: TransactionDraft) throws -> TransactionSnapshot
    func updateTransaction(id: UUID, draft: TransactionDraft) throws -> TransactionSnapshot
    func deleteTransaction(id: UUID, operationID: UUID) throws
    func transaction(id: UUID) throws -> TransactionSnapshot?
    func ledger(forWallet walletID: UUID) throws -> [LedgerEntry]
    /// Wallet-scoped query; returns snapshots in history's stable order.
    func transactions(forWallet walletID: UUID, matching query: TransactionQuery) throws -> [TransactionSnapshot]
}
