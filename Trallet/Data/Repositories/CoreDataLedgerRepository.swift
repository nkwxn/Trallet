//
//  CoreDataLedgerRepository.swift
//  Trallet
//
//  The authoritative wallet/transaction persistence layer. Every mutation is
//  validated, applied once, reconciled through the ledger, saved once and rolled
//  back on failure. Mutations resolve targets by persistent identity only.
//

import CoreData
import UIKit

final class CoreDataLedgerRepository: WalletRepositoryProtocol, TransactionRepositoryProtocol, LedgerStoreResetting {
    static let maximumAttachmentsPerTransaction = 5
    static let maximumAttachmentBytes = 5 * 1024 * 1024

    private let context: NSManagedObjectContext

    // Duplicate-submission protection. Main-thread confined (UI driven).
    private var inFlight: Set<UUID> = []
    private var createdWallets: [UUID: UUID] = [:]
    private var createdTransactions: [UUID: UUID] = [:]
    private var completedDeletions: Set<UUID> = []
    private var registryOrder: [UUID] = []
    private let registryLimit = 64

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    // MARK: - Wallet operations

    func createWallet(_ draft: WalletDraft) throws -> WalletSnapshot {
        assert(Thread.isMainThread, "Repository mutations must run on the main thread")
        if let existingID = createdWallets[draft.operationID], let snapshot = try wallet(id: existingID) {
            return snapshot
        }
        try beginOperation(draft.operationID)
        defer { endOperation(draft.operationID) }

        try validate(draft)

        let walletID: UUID = try withRollback {
            let wallet = try insertWallet()
            let id = UUID()
            wallet.id = id
            wallet.walletName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            wallet.walletBaseCurrency = draft.currency.code
            wallet.currencyScale = draft.currency.scale
            wallet.walletThumb = draft.thumbText
            wallet.walletThumbBG = Self.color(from: draft.thumbBackgroundData) ?? UIColor.systemGray
            wallet.walletCreationDate = draft.createdAt
            wallet.updatedAt = draft.createdAt
            wallet.walletBaseBalance = 0
            wallet.homeCurrencyCode = draft.homeCurrency?.code
            wallet.homeCurrencyScale = draft.homeCurrency?.scale ?? 0
            if draft.homeCurrency == nil {
                wallet.setPrimitiveValue(nil, forKey: "homeCurrencyScale")
            }
            if let rate = draft.defaultRate {
                wallet.defaultHomeRate = NSDecimalNumber(decimal: rate.rate)
                wallet.defaultRateAt = rate.capturedAt
                wallet.defaultRateSource = rate.source.rawValue
                wallet.walletOriginCurrency = rate.homeCurrency.code
            }
            if let limit = draft.cardLimit {
                wallet.cardLimitMinor = limit.minorUnits
                wallet.cardLimitCurrencyCode = limit.currency.code
                wallet.walletCreditCardCurrency = limit.currency.code
                wallet.walletCreditCardLimit = ManagedMapper.decimalDouble(limit)
            }

            let opening = try insertTransaction()
            opening.id = UUID()
            opening.parentWallet = wallet
            opening.kind = TransactionKind.openingBalance.rawValue
            opening.amountMinor = draft.openingBalance.minorUnits
            opening.currencyCode = draft.currency.code
            opening.currencyScale = draft.currency.scale
            opening.transType = "Income"
            opening.transCategory = "Opening Balance"
            opening.transAmount = ManagedMapper.decimalDouble(draft.openingBalance)
            opening.transDateTime = draft.createdAt
            opening.createdAt = draft.createdAt
            opening.updatedAt = draft.createdAt

            if let rate = draft.defaultRate {
                try ManagedMapper.applyHomeSnapshot(rate, to: opening, amount: draft.openingBalance)
                if let homeAmount = try? rate.homeAmount(for: draft.openingBalance) {
                    wallet.walletOriginConvertionCash = ManagedMapper.decimalDouble(homeAmount)
                }
            }

            ManagedMapper.reconcileLegacyTotals(for: wallet)
            try save()
            return id
        }

        rememberCreatedWallet(draft.operationID, walletID)
        guard let snapshot = try wallet(id: walletID) else { throw RepositoryError.storage }
        return snapshot
    }

    func wallet(id: UUID) throws -> WalletSnapshot? {
        guard let wallet = try fetchWallet(id: id) else { return nil }
        return try ManagedMapper.walletSnapshot(for: wallet)
    }

    func wallets() throws -> [WalletSnapshot] {
        let request = NSFetchRequest<Wallet>(entityName: "Wallet")
        request.sortDescriptors = [
            NSSortDescriptor(key: "walletCreationDate", ascending: false),
            NSSortDescriptor(key: "walletName", ascending: true)
        ]
        return try context.fetch(request).map { try ManagedMapper.walletSnapshot(for: $0) }
    }

    func updateWallet(id: UUID, metadata: WalletMetadataUpdate) throws {
        guard let wallet = try fetchWallet(id: id) else { throw RepositoryError.notFound }
        guard wallet.archivedAt == nil else { throw RepositoryError.archivedReadOnly }
        let name = metadata.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw RepositoryError.validation(.emptyName) }

        try withRollback {
            wallet.walletName = name
            wallet.walletThumb = metadata.thumbText
            if let data = metadata.thumbBackgroundData, let color = Self.color(from: data) {
                wallet.walletThumbBG = color
            }
            wallet.updatedAt = Date()
            try save()
        }
    }

    func deleteWallet(id: UUID, operationID: UUID) throws {
        assert(Thread.isMainThread, "Repository mutations must run on the main thread")
        if completedDeletions.contains(operationID) { return }
        try beginOperation(operationID)
        defer { endOperation(operationID) }

        guard let wallet = try fetchWallet(id: id) else { throw RepositoryError.notFound }
        try withRollback {
            context.delete(wallet)
            try save()
        }
        completedDeletions.insert(operationID)
    }

    func setBudget(id: UUID, budget: Money?) throws {
        guard let wallet = try fetchWallet(id: id) else { throw RepositoryError.notFound }
        guard wallet.archivedAt == nil else { throw RepositoryError.archivedReadOnly }
        if let budget = budget {
            guard budget.minorUnits > 0 else {
                throw RepositoryError.validation(.nonPositiveAmount)
            }
            guard let currency = ManagedMapper.currency(for: wallet), currency.code == budget.currency.code else {
                throw RepositoryError.validation(.amountCurrencyMismatch)
            }
        }
        try withRollback {
            if let budget = budget {
                wallet.budgetMinor = budget.minorUnits
            } else {
                wallet.setPrimitiveValue(nil, forKey: "budgetMinor")
            }
            wallet.updatedAt = Date()
            try save()
        }
    }

    func setArchived(id: UUID, at date: Date?) throws {
        guard let wallet = try fetchWallet(id: id) else { throw RepositoryError.notFound }
        try withRollback {
            wallet.archivedAt = date
            wallet.updatedAt = Date()
            try save()
        }
    }

    // MARK: - Ledger reset

    /// Deletes every wallet, transaction and attachment in a single save.
    /// Every entity is deleted explicitly so orphan rows left by older deletes
    /// cannot survive. On save failure the context is rolled back and nothing
    /// is committed. Transactional integrity comes from the single save.
    func deleteAllLedgerData() throws {
        assert(Thread.isMainThread, "Repository mutations must run on the main thread")
        do {
            try withRollback {
                for wallet in try context.fetch(NSFetchRequest<Wallet>(entityName: "Wallet")) {
                    context.delete(wallet)
                }
                for transaction in try context.fetch(NSFetchRequest<Transaction>(entityName: "Transaction")) where !transaction.isDeleted {
                    context.delete(transaction)
                }
                for attachment in try context.fetch(NSFetchRequest<Attachment>(entityName: "Attachment")) where !attachment.isDeleted {
                    context.delete(attachment)
                }
                try save()
            }
        } catch {
            throw LedgerResetError.storage
        }

        clearOperationRegistry()

        do {
            guard try countEntity(named: "Wallet") == 0,
                  try countEntity(named: "Transaction") == 0,
                  try countEntity(named: "Attachment") == 0 else {
                throw LedgerResetError.incomplete
            }
        } catch is LedgerResetError {
            throw LedgerResetError.incomplete
        } catch {
            throw LedgerResetError.incomplete
        }
    }

    private func countEntity(named entityName: String) throws -> Int {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
        return try context.count(for: request)
    }

    private func clearOperationRegistry() {
        inFlight.removeAll()
        createdWallets.removeAll()
        createdTransactions.removeAll()
        completedDeletions.removeAll()
        registryOrder.removeAll()
    }

    // MARK: - Transaction operations

    func createTransaction(_ draft: TransactionDraft) throws -> TransactionSnapshot {
        assert(Thread.isMainThread, "Repository mutations must run on the main thread")
        if let existingID = createdTransactions[draft.operationID], let snapshot = try transaction(id: existingID) {
            return snapshot
        }
        try beginOperation(draft.operationID)
        defer { endOperation(draft.operationID) }

        guard let wallet = try fetchWallet(id: draft.walletID) else { throw RepositoryError.notFound }
        guard wallet.archivedAt == nil else { throw RepositoryError.archivedReadOnly }
        guard let currency = ManagedMapper.currency(for: wallet) else {
            throw RepositoryError.validation(.unsupportedCurrency)
        }
        try validate(draft, walletCurrency: currency)

        let transactionID: UUID = try withRollback {
            let transaction = try insertTransaction()
            let id = UUID()
            transaction.id = id
            transaction.parentWallet = wallet
            try apply(draft, paymentMethod: Self.method(for: draft), to: transaction, isNew: true)
            try replaceAttachments(draft, on: transaction, existing: [], mode: .create)
            ManagedMapper.reconcileLegacyTotals(for: wallet)
            wallet.updatedAt = Date()
            try save()
            return id
        }

        rememberCreatedTransaction(draft.operationID, transactionID)
        guard let snapshot = try transaction(id: transactionID) else { throw RepositoryError.storage }
        return snapshot
    }

    func updateTransaction(id: UUID, draft: TransactionDraft) throws -> TransactionSnapshot {
        assert(Thread.isMainThread, "Repository mutations must run on the main thread")
        guard let request = try fetchTransaction(id: id) else { throw RepositoryError.notFound }
        guard let wallet = request.parentWallet else { throw RepositoryError.notFound }
        guard wallet.archivedAt == nil else { throw RepositoryError.archivedReadOnly }
        guard let currency = ManagedMapper.currency(for: wallet) else {
            throw RepositoryError.validation(.unsupportedCurrency)
        }
        if request.kind.flatMap(TransactionKind.init(rawValue:)) == .openingBalance {
            throw RepositoryError.protectedEntry
        }
        guard draft.kind != .openingBalance else { throw RepositoryError.protectedEntry }
        try validate(draft, walletCurrency: currency)

        try withRollback {
            try apply(draft, paymentMethod: Self.method(for: draft), to: request, isNew: false)
            let existing = request.attachments as? Set<Attachment> ?? []
            if draft.replacesAttachments {
                try replaceAttachments(draft, on: request, existing: Array(existing), mode: .replace)
            } else {
                try replaceAttachments(draft, on: request, existing: Array(existing), mode: .append)
            }
            ManagedMapper.reconcileLegacyTotals(for: wallet)
            wallet.updatedAt = Date()
            try save()
        }

        guard let snapshot = try transaction(id: id) else { throw RepositoryError.storage }
        return snapshot
    }

    func deleteTransaction(id: UUID, operationID: UUID) throws {
        assert(Thread.isMainThread, "Repository mutations must run on the main thread")
        if completedDeletions.contains(operationID) { return }
        try beginOperation(operationID)
        defer { endOperation(operationID) }

        guard let transaction = try fetchTransaction(id: id) else { throw RepositoryError.notFound }
        if transaction.kind.flatMap(TransactionKind.init(rawValue:)) == .openingBalance {
            throw RepositoryError.protectedEntry
        }
        guard let wallet = transaction.parentWallet else { throw RepositoryError.notFound }
        guard wallet.archivedAt == nil else { throw RepositoryError.archivedReadOnly }

        try withRollback {
            context.delete(transaction)
            ManagedMapper.reconcileLegacyTotals(for: wallet)
            wallet.updatedAt = Date()
            try save()
        }
        completedDeletions.insert(operationID)
    }

    func transaction(id: UUID) throws -> TransactionSnapshot? {
        guard let transaction = try fetchTransaction(id: id) else { return nil }
        guard let wallet = transaction.parentWallet,
              let currency = ManagedMapper.currency(for: wallet) else {
            throw RepositoryError.validation(.unsupportedCurrency)
        }
        return try ManagedMapper.transactionSnapshot(for: transaction, walletCurrency: currency)
    }

    func ledger(forWallet walletID: UUID) throws -> [LedgerEntry] {
        guard let wallet = try fetchWallet(id: walletID) else { throw RepositoryError.notFound }
        return ManagedMapper.ledgerEntries(for: wallet)
    }

    func transactions(forWallet walletID: UUID, matching query: TransactionQuery) throws -> [TransactionSnapshot] {
        guard let wallet = try fetchWallet(id: walletID) else { throw RepositoryError.notFound }
        guard let currency = ManagedMapper.currency(for: wallet) else {
            throw RepositoryError.validation(.unsupportedCurrency)
        }
        let calendar = Calendar.current
        let transactions = wallet.transactions?.allObjects as? [Transaction] ?? []
        return transactions.compactMap { transaction in
            guard let entry = ManagedMapper.ledgerEntry(from: transaction, walletCurrency: currency),
                  TransactionQueryMatcher.matches(entry: entry, query: query, calendar: calendar) else {
                return nil
            }
            return try? ManagedMapper.transactionSnapshot(for: transaction, walletCurrency: currency)
        }
    }

    // MARK: - Validation

    private func validate(_ draft: WalletDraft) throws {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RepositoryError.validation(.emptyName)
        }
        guard draft.openingBalance.currency.code == draft.currency.code else {
            throw RepositoryError.validation(.amountCurrencyMismatch)
        }
        guard draft.openingBalance.minorUnits >= 0 else {
            throw RepositoryError.validation(.negativeOpeningBalance)
        }
        if let rate = draft.defaultRate {
            do {
                try rate.validate(forAccountingCurrency: draft.currency)
            } catch {
                throw RepositoryError.validation(.invalidRate)
            }
        }
        if let limit = draft.cardLimit, limit.currency.code != draft.currency.code {
            // Card limits in another currency are recorded as reference values;
            // the limit currency is carried by the draft itself.
            guard draft.cardLimitCurrency != nil else {
                throw RepositoryError.validation(.amountCurrencyMismatch)
            }
        }
    }

    private func validate(_ draft: TransactionDraft, walletCurrency: CurrencyMetadata) throws {
        guard draft.kind != .openingBalance else { throw RepositoryError.protectedEntry }
        guard draft.amount.currency.code == walletCurrency.code else {
            throw RepositoryError.validation(.amountCurrencyMismatch)
        }
        guard draft.amount.minorUnits > 0 else {
            throw RepositoryError.validation(.nonPositiveAmount)
        }
        guard !draft.category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RepositoryError.validation(.emptyCategory)
        }
        if let method = draft.paymentMethod, method != Self.method(for: draft) {
            throw RepositoryError.validation(.invalidPaymentMethod)
        }
        if let rate = draft.rateSnapshot {
            do {
                try rate.validate(forAccountingCurrency: walletCurrency)
            } catch {
                throw RepositoryError.validation(.invalidRate)
            }
        }
        guard draft.attachments.count <= Self.maximumAttachmentsPerTransaction else {
            throw RepositoryError.validation(.attachmentLimitExceeded)
        }
        for attachment in draft.attachments where attachment.data.count > Self.maximumAttachmentBytes {
            throw RepositoryError.validation(.attachmentTooLarge)
        }
    }

    private static func method(for draft: TransactionDraft) -> PaymentMethod? {
        PaymentMethod.forKind(draft.kind)
    }

    // MARK: - Applying drafts

    private func apply(
        _ draft: TransactionDraft,
        paymentMethod method: PaymentMethod?,
        to transaction: Transaction,
        isNew: Bool
    ) throws {
        transaction.kind = draft.kind.rawValue
        transaction.amountMinor = draft.amount.minorUnits
        transaction.currencyCode = draft.amount.currency.code
        transaction.currencyScale = draft.amount.currency.scale
        transaction.transType = draft.kind.isFunding ? "Income" : "Expense"
        transaction.transCategory = draft.category
        transaction.transAmount = ManagedMapper.decimalDouble(draft.amount)
        transaction.transDateTime = draft.date
        transaction.paymentMethod = method?.rawValue
        transaction.transPaymentMethod = Self.legacyMethodString(for: draft.kind)
        transaction.transNotes = draft.notes
        transaction.locationName = draft.location?.name
        transaction.transLocationKeyword = draft.location?.name
        if let latitude = draft.location?.latitude, let longitude = draft.location?.longitude {
            transaction.latitude = latitude
            transaction.longitude = longitude
        } else {
            transaction.setPrimitiveValue(nil, forKey: "latitude")
            transaction.setPrimitiveValue(nil, forKey: "longitude")
        }

        if let date = draft.date {
            if isNew || transaction.createdAt == nil { transaction.createdAt = date }
        } else if isNew {
            transaction.createdAt = nil
        }
        transaction.updatedAt = isNew ? (draft.date ?? Date()) : Date()

        if let snapshot = draft.rateSnapshot {
            try ManagedMapper.applyHomeSnapshot(snapshot, to: transaction, amount: draft.amount)
        } else if let existingSnapshot = ManagedMapper.rateSnapshot(from: transaction) {
            // Recompute the home equivalent with the original snapshot.
            try ManagedMapper.applyHomeSnapshot(existingSnapshot, to: transaction, amount: draft.amount)
        }
    }

    private static func legacyMethodString(for kind: TransactionKind) -> String? {
        switch kind {
        case .cashExpense: return WalletStatusType.cash.rawValue
        case .cardExpense: return WalletStatusType.cc.rawValue
        case .openingBalance, .topUp: return nil
        }
    }

    private enum AttachmentMode {
        case create
        case replace
        case append
    }

    private func replaceAttachments(
        _ draft: TransactionDraft,
        on transaction: Transaction,
        existing: [Attachment],
        mode: AttachmentMode
    ) throws {
        switch mode {
        case .create:
            try insertAttachments(draft.attachments, on: transaction, startingSortOrder: 0)
        case .replace:
            for attachment in existing {
                context.delete(attachment)
            }
            try insertAttachments(draft.attachments, on: transaction, startingSortOrder: 0)
        case .append:
            try insertAttachments(draft.attachments, on: transaction, startingSortOrder: Int16(existing.count))
        }
    }

    private func insertAttachments(_ drafts: [AttachmentDraft], on transaction: Transaction, startingSortOrder: Int16) throws {
        for (index, draft) in drafts.enumerated() {
            let attachment = try insertAttachment()
            attachment.id = UUID()
            attachment.transaction = transaction
            attachment.content = draft.data
            attachment.mimeType = draft.mimeType
            attachment.createdAt = draft.capturedAt
            attachment.sortOrder = startingSortOrder + Int16(index)
        }
    }

    // MARK: - Entity helpers

    private func insertWallet() throws -> Wallet {
        guard let wallet = NSEntityDescription.insertNewObject(forEntityName: "Wallet", into: context) as? Wallet else {
            throw RepositoryError.storage
        }
        return wallet
    }

    private func insertTransaction() throws -> Transaction {
        guard let transaction = NSEntityDescription.insertNewObject(forEntityName: "Transaction", into: context) as? Transaction else {
            throw RepositoryError.storage
        }
        return transaction
    }

    private func insertAttachment() throws -> Attachment {
        guard let attachment = NSEntityDescription.insertNewObject(forEntityName: "Attachment", into: context) as? Attachment else {
            throw RepositoryError.storage
        }
        return attachment
    }

    private func fetchWallet(id: UUID) throws -> Wallet? {
        let request = NSFetchRequest<Wallet>(entityName: "Wallet")
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private func fetchTransaction(id: UUID) throws -> Transaction? {
        let request = NSFetchRequest<Transaction>(entityName: "Transaction")
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private func save() throws {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            throw RepositoryError.storage
        }
    }

    private func withRollback<T>(_ work: () throws -> T) throws -> T {
        do {
            return try work()
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func color(from data: Data?) -> UIColor? {
        guard let data = data else { return nil }
        return (try? NSKeyedUnarchiver.unarchivedObject(ofClass: UIColor.self, from: data)) ?? nil
    }

    // MARK: - Operation registry

    private func beginOperation(_ operationID: UUID) throws {
        guard !inFlight.contains(operationID) else { throw RepositoryError.duplicateInFlight }
        inFlight.insert(operationID)
    }

    private func endOperation(_ operationID: UUID) {
        inFlight.remove(operationID)
    }

    private func rememberCreatedWallet(_ operationID: UUID, _ walletID: UUID) {
        createdWallets[operationID] = walletID
        trimRegistry(with: operationID)
    }

    private func rememberCreatedTransaction(_ operationID: UUID, _ transactionID: UUID) {
        createdTransactions[operationID] = transactionID
        trimRegistry(with: operationID)
    }

    private func trimRegistry(with operationID: UUID) {
        registryOrder.append(operationID)
        while registryOrder.count > registryLimit {
            let oldest = registryOrder.removeFirst()
            createdWallets[oldest] = nil
            createdTransactions[oldest] = nil
            completedDeletions.remove(oldest)
        }
    }
}
