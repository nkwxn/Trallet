//
//  CoreDataHelper.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//
//  Transitional compatibility facade over the shared repository. All financial
//  writes go through the repository and the ledger; the Double parameters and
//  legacy fields at this boundary are a documented legacy compatibility layer.
//

import Foundation
import UIKit
import CoreData
import MapKit

class CoreDataHelper {

    // MARK: - Variables (Context and Arrays)

    static let openingBalanceCategory = "Opening Balance"

    let context: NSManagedObjectContext
    private let repository: CoreDataLedgerRepository

    /// Shared validated persistence path for SwiftUI features (budget editor).
    var ledgerRepository: CoreDataLedgerRepository { repository }

    // Array of Wallets and Transactions
    var walletsArray = [Wallet]()
    var transactionsArray = [Transaction]()

    // DateFormatter to record if this created at the same day
    var dateFormat = DateFormatter()
    var today = Date()

    init(context: NSManagedObjectContext) {
        self.context = context
        self.repository = CoreDataLedgerRepository(context: context)
        load()
        dateFormat.dateStyle = .full
        dateFormat.timeStyle = .none
    }

    convenience init() {
        let context = (UIApplication.shared.delegate as! AppDelegate).persistentContainer.viewContext
        self.init(context: context)
    }

    // MARK: - CREATE Methods for Wallet

    // Base: currency used for recording transactions
    // Origin: currency used as the basis for the conversion rate
    @discardableResult
    func createNewWallet(thumbBackground: UIColor, thumbText: String, name: String, baseCurrency: String, baseCash: Double, originCurrency: String? = nil, originCash: Double? = nil, moneyChangedDate: Date? = nil, ccCurrency: String? = nil, ccLimit: Double? = nil) -> Bool {
        guard let currency = CurrencyMetadata(code: baseCurrency) else {
            AppLog.persistence.error("Wallet creation rejected: unsupported currency code")
            return false
        }

        var homeCurrency: CurrencyMetadata?
        var defaultRate: ExchangeRateSnapshot?
        if let originCurrency = originCurrency, let origin = CurrencyMetadata(code: originCurrency) {
            homeCurrency = origin
            if origin.code == currency.code {
                defaultRate = try? ExchangeRateSnapshot(homeCurrency: origin, rate: 1, source: .manual, capturedAt: moneyChangedDate ?? Date())
            } else if let originCash = originCash, originCash > 0, baseCash > 0 {
                let originDecimal = Decimal(string: String(describing: originCash), locale: Locale(identifier: "en_US_POSIX")) ?? 0
                let baseDecimal = Decimal(string: String(describing: baseCash), locale: Locale(identifier: "en_US_POSIX")) ?? 0
                if baseDecimal > 0 {
                    defaultRate = try? ExchangeRateSnapshot(
                        homeCurrency: origin,
                        rate: originDecimal / baseDecimal,
                        source: .manual,
                        capturedAt: moneyChangedDate ?? Date()
                    )
                }
            }
        }

        var cardLimit: Money?
        var cardLimitCurrency: CurrencyMetadata?
        if let ccCurrency = ccCurrency,
           let limitCurrency = CurrencyMetadata(code: ccCurrency),
           let ccLimit = ccLimit {
            cardLimit = Money.legacy(ccLimit, currency: limitCurrency).money
            cardLimitCurrency = limitCurrency
        }

        let draft = WalletDraft(
            name: name,
            currency: currency,
            openingBalance: Money.legacy(baseCash, currency: currency).money,
            homeCurrency: homeCurrency,
            defaultRate: defaultRate,
            cardLimit: cardLimit,
            cardLimitCurrency: cardLimitCurrency,
            thumbText: thumbText,
            thumbBackgroundData: Self.thumbBackgroundData(from: thumbBackground)
        )

        do {
            let snapshot = try repository.createWallet(draft)
            load()
            moveWalletToEnd(id: snapshot.id)
            return true
        } catch {
            AppLog.persistence.error("Wallet creation failed: \(String(describing: error))")
            return false
        }
    }

    // MARK: - READ Methods for Wallet
    func getSpecificWallet(at index: Int) -> Wallet {
        return walletsArray[index]
    }

    func getSpecificWallet(matching objectID: NSManagedObjectID) -> Wallet? {
        return walletsArray.first { $0.objectID == objectID }
    }

    /// Active wallets, deterministically sorted by most recently updated with a
    /// creation-date/name fallback for legacy records.
    var activeWallets: [Wallet] {
        Self.sortedWallets(walletsArray.filter { $0.archivedAt == nil })
    }

    /// Archived wallets use the same deterministic ordering.
    var archivedWallets: [Wallet] {
        Self.sortedWallets(walletsArray.filter { $0.archivedAt != nil })
    }

    static func sortedWallets(_ wallets: [Wallet]) -> [Wallet] {
        wallets.sorted { lhs, rhs in
            let left = lhs.updatedAt ?? lhs.walletCreationDate ?? .distantPast
            let right = rhs.updatedAt ?? rhs.walletCreationDate ?? .distantPast
            if left != right { return left > right }
            let leftName = lhs.walletName ?? ""
            let rightName = rhs.walletName ?? ""
            if leftName != rightName { return leftName < rightName }
            return (lhs.id?.uuidString ?? "") < (rhs.id?.uuidString ?? "")
        }
    }

    func walletSnapshot(_ wallet: Wallet) -> WalletSnapshot? {
        try? ManagedMapper.walletSnapshot(for: wallet)
    }

    /// Archives or restores a wallet through the repository. Returns false and
    /// leaves the record unchanged on failure.
    @discardableResult
    func setArchived(_ wallet: Wallet, archived: Bool) -> Bool {
        guard let identity = ensureIdentity(for: wallet) else { return false }
        do {
            try repository.setArchived(id: identity, at: archived ? Date() : nil)
            load()
            return true
        } catch {
            AppLog.persistence.error("Wallet archive update failed: \(String(describing: error))")
            return false
        }
    }

    // MARK: - UPDATE Methods for Wallet
    /// Updates wallet metadata (name and thumbnail) in one save, identified by
    /// persistent identity. Returns false and rolls back on save failure.
    /// Balances and currencies are intentionally not touched here.
    @discardableResult
    func updateWalletInfo(_ wallet: Wallet, name: String, thumbText: String, thumbBackground: UIColor) -> Bool {
        guard let identity = ensureIdentity(for: wallet) else { return false }
        let metadata = WalletMetadataUpdate(
            name: name,
            thumbText: thumbText,
            thumbBackgroundData: Self.thumbBackgroundData(from: thumbBackground)
        )
        do {
            try repository.updateWallet(id: identity, metadata: metadata)
            load()
            return true
        } catch {
            AppLog.persistence.error("Wallet update failed: \(String(describing: error))")
            return false
        }
    }

    // MARK: - DELETE Methods
    @discardableResult
    func deleteWallet(at index: Int) -> Bool {
        guard walletsArray.indices.contains(index) else { return false }
        return deleteWallet(walletsArray[index])
    }

    /// Deletes a wallet by persistent identity (never by name or position).
    @discardableResult
    func deleteWallet(_ wallet: Wallet) -> Bool {
        guard let identity = ensureIdentity(for: wallet) else { return false }
        do {
            try repository.deleteWallet(id: identity, operationID: UUID())
            load()
            return true
        } catch {
            AppLog.persistence.error("Wallet deletion failed: \(String(describing: error))")
            return false
        }
    }

    /// Deletes one transaction by persistent identity. The protected opening
    /// balance entry is rejected.
    @discardableResult
    func deleteTransaction(_ transaction: Transaction) -> Bool {
        guard transaction.transCategory != Self.openingBalanceCategory,
              transaction.kind.flatMap(TransactionKind.init(rawValue:)) != .openingBalance,
              let identity = transaction.id else { return false }
        do {
            try repository.deleteTransaction(id: identity, operationID: UUID())
            load()
            return true
        } catch {
            AppLog.persistence.error("Transaction deletion failed: \(String(describing: error))")
            return false
        }
    }

    // MARK: - CREATE Methods for Transaction
    @discardableResult
    func createTransaction(_ wallet: Wallet, for type: TransactionType, category: String, date transactionDate: Date, amount: Double, paymentMethod method: WalletStatusType, location: MKMapItem? = nil, manualLocationName: String? = nil, note: String? = nil, attachments: [UIImage]? = nil) -> Bool {
        guard let currency = ManagedMapper.currency(for: wallet) else { return false }
        return createTransaction(
            wallet,
            for: type,
            category: category,
            date: transactionDate,
            amount: Money.legacy(amount, currency: currency).money,
            paymentMethod: method,
            location: location,
            manualLocationName: manualLocationName,
            note: note,
            attachments: attachments,
            operationID: UUID()
        )
    }

    /// Creates a transaction from an exact `Money` value (no Double arithmetic),
    /// with a stable `operationID` for duplicate-submission protection.
    @discardableResult
    func createTransaction(_ wallet: Wallet, for type: TransactionType, category: String, date transactionDate: Date, amount: Money, paymentMethod method: WalletStatusType, location: MKMapItem? = nil, manualLocationName: String? = nil, note: String? = nil, attachments: [UIImage]? = nil, operationID: UUID = UUID()) -> Bool {
        guard let walletID = ensureIdentity(for: wallet),
              let currency = ManagedMapper.currency(for: wallet),
              amount.currency.code == currency.code else { return false }

        let kind: TransactionKind = type == .income ? .topUp : (method == .cc ? .cardExpense : .cashExpense)
        let draft = TransactionDraft(
            operationID: operationID,
            walletID: walletID,
            kind: kind,
            amount: amount,
            category: category,
            date: transactionDate,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: note,
            location: Self.locationInfo(from: location, manualName: manualLocationName),
            attachments: Self.attachmentDrafts(from: attachments),
            replacesAttachments: attachments != nil
        )

        do {
            let snapshot = try repository.createTransaction(draft)
            load()
            moveTransactionToEnd(id: snapshot.id)
            if let created = transactionsArray.first(where: { $0.id == snapshot.id }) {
                mirrorLegacyPayload(on: created, images: attachments, item: location, clearsLocation: false)
            }
            return true
        } catch {
            AppLog.persistence.error("Transaction creation failed: \(String(describing: error))")
            return false
        }
    }

    // MARK: - READ Methods for Transaction

    /// Day headers in the requested order; `nil` marks the trailing
    /// unknown-date section for legacy rows. Never crashes on missing dates.
    func getTransactionsHeader(for wallet: Wallet, query: TransactionQuery = .all, sortOrder: TransactionSortOrder = .newestFirst) -> [Date?] {
        return transactionSections(for: wallet, query: query, sortOrder: sortOrder).map { $0.day }
    }

    func readAllTransactions(for wallet: Wallet, query: TransactionQuery = .all, sortOrder: TransactionSortOrder = .newestFirst) -> [[Transaction]] {
        return transactionSections(for: wallet, query: query, sortOrder: sortOrder).map { $0.items }
    }

    /// Returns both section rows and their date headers from a single grouping
    /// pass so callers can cache the result instead of recomputing for every
    /// table data-source callback.
    func transactionSectionSnapshot(
        for wallet: Wallet,
        query: TransactionQuery = .all,
        sortOrder: TransactionSortOrder = .newestFirst
    ) -> (sections: [[Transaction]], headers: [Date?]) {
        let grouped = transactionSections(for: wallet, query: query, sortOrder: sortOrder)
        return (grouped.map { $0.items }, grouped.map { $0.day })
    }

    private func transactionSections(for wallet: Wallet, query: TransactionQuery, sortOrder: TransactionSortOrder) -> [(day: Date?, items: [Transaction])] {
        let calendar = Calendar.current
        let walletCurrency = ManagedMapper.currency(for: wallet)
        let walletTransactions = transactionsArray.filter { transaction in
            guard let parent = transaction.parentWallet else { return false }
            return parent.objectID == wallet.objectID
        }

        func matchesQuery(_ transaction: Transaction) -> Bool {
            guard let currency = walletCurrency,
                  let entry = ManagedMapper.ledgerEntry(from: transaction, walletCurrency: currency) else {
                return false
            }
            return TransactionQueryMatcher.matches(entry: entry, query: query, calendar: calendar)
        }

        func stableOrder(_ lhs: Transaction, _ rhs: Transaction) -> Bool {
            let leftStamp = lhs.updatedAt ?? lhs.createdAt ?? lhs.transDateTime ?? .distantPast
            let rightStamp = rhs.updatedAt ?? rhs.createdAt ?? rhs.transDateTime ?? .distantPast
            if leftStamp != rightStamp { return leftStamp > rightStamp }
            return (lhs.id?.uuidString ?? "") < (rhs.id?.uuidString ?? "")
        }

        // Skip the per-row ledger mapping entirely when no query is active.
        let matching = query.hasActiveFilters ? walletTransactions.filter(matchesQuery) : walletTransactions
        let dated = matching.filter { $0.transDateTime != nil }.sorted { lhs, rhs in
            guard let leftDate = lhs.transDateTime, let rightDate = rhs.transDateTime else { return false }
            if leftDate != rightDate {
                return sortOrder == .newestFirst ? leftDate > rightDate : leftDate < rightDate
            }
            return stableOrder(lhs, rhs)
        }
        let undated = matching.filter { $0.transDateTime == nil }.sorted(by: stableOrder)

        var sections: [(day: Date?, items: [Transaction])] = []
        var currentDay: Date?
        var currentItems: [Transaction] = []

        for transaction in dated {
            guard let date = transaction.transDateTime else { continue }
            let day = calendar.startOfDay(for: date)
            if let existingDay = currentDay, existingDay == day {
                currentItems.append(transaction)
            } else {
                if let existingDay = currentDay {
                    sections.append((existingDay, currentItems))
                }
                currentDay = day
                currentItems = [transaction]
            }
        }
        if let existingDay = currentDay {
            sections.append((existingDay, currentItems))
        }
        if !undated.isEmpty {
            sections.append((nil, undated))
        }
        return sections
    }

    // MARK: - UPDATE Methods for Transaction
    @discardableResult
    func updateTransaction(for transaction: Transaction, on wallet: Wallet, type: TransactionType, category: String, date transactionDate: Date, amount: Double, paymentMethod method: WalletStatusType, location: MKMapItem? = nil, manualLocationName: String? = nil, note: String? = nil, attachments: [UIImage]? = nil) -> Bool {
        guard let currency = ManagedMapper.currency(for: wallet) else { return false }
        return updateTransaction(
            for: transaction,
            on: wallet,
            type: type,
            category: category,
            date: transactionDate,
            amount: Money.legacy(amount, currency: currency).money,
            paymentMethod: method,
            location: location,
            manualLocationName: manualLocationName,
            note: note,
            attachments: attachments,
            operationID: UUID()
        )
    }

    /// Updates a transaction from an exact `Money` value with a stable
    /// `operationID`.
    @discardableResult
    func updateTransaction(for transaction: Transaction, on wallet: Wallet, type: TransactionType, category: String, date transactionDate: Date, amount: Money, paymentMethod method: WalletStatusType, location: MKMapItem? = nil, manualLocationName: String? = nil, note: String? = nil, attachments: [UIImage]? = nil, operationID: UUID = UUID()) -> Bool {
        guard transaction.parentWallet == wallet else { return false }
        guard transaction.transCategory != Self.openingBalanceCategory else { return false }
        guard !amount.isNegative, !amount.isZero else { return false }
        guard let transactionID = ensureIdentity(for: transaction),
              let walletID = wallet.id,
              let currency = ManagedMapper.currency(for: wallet),
              amount.currency.code == currency.code else { return false }

        let kind: TransactionKind = type == .income ? .topUp : (method == .cc ? .cardExpense : .cashExpense)
        let draft = TransactionDraft(
            operationID: operationID,
            walletID: walletID,
            kind: kind,
            amount: amount,
            category: category,
            date: transactionDate,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: note,
            location: Self.locationInfo(from: location, manualName: manualLocationName),
            attachments: Self.attachmentDrafts(from: attachments),
            replacesAttachments: attachments != nil
        )

        do {
            _ = try repository.updateTransaction(id: transactionID, draft: draft)
            load()
            mirrorLegacyPayload(on: transaction, images: attachments, item: location, clearsLocation: true)
            return true
        } catch {
            AppLog.persistence.error("Transaction update failed: \(String(describing: error))")
            return false
        }
    }

    // MARK: - Load all data to arrays

    func load() {
        let transactionRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        let walletRequest: NSFetchRequest<Wallet> = Wallet.fetchRequest()
        do {
            walletsArray = try context.fetch(walletRequest)
            transactionsArray = try context.fetch(transactionRequest)
        } catch {
            AppLog.persistence.error("Fetch failed: \(String(describing: type(of: error)))")
        }
    }

    // MARK: - Save data after performing CRUD methods.

    @discardableResult
    func save() -> Bool {
        guard context.hasChanges else { return true }
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            return false
        }
    }

    // MARK: - Identity helpers

    /// Fetch order is not guaranteed by Core Data, so newly created records are
    /// moved to the end of the compatibility arrays (legacy callers use `.last`).
    private func moveWalletToEnd(id: UUID) {
        guard let index = walletsArray.firstIndex(where: { $0.id == id }) else { return }
        let wallet = walletsArray.remove(at: index)
        walletsArray.append(wallet)
    }

    private func moveTransactionToEnd(id: UUID) {
        guard let index = transactionsArray.firstIndex(where: { $0.id == id }) else { return }
        let transaction = transactionsArray.remove(at: index)
        transactionsArray.append(transaction)
    }

    private func ensureIdentity(for wallet: Wallet) -> UUID? {
        if let id = wallet.id { return id }
        guard let currency = ManagedMapper.currency(for: wallet) else { return nil }
        let id = UUID()
        wallet.id = id
        wallet.currencyScale = currency.scale
        wallet.updatedAt = wallet.walletCreationDate
        return save() ? id : nil
    }

    private func ensureIdentity(for transaction: Transaction) -> UUID? {
        if let id = transaction.id { return id }
        let id = UUID()
        transaction.id = id
        return save() ? id : nil
    }

    // MARK: - Legacy conversion helpers

    /// Derives the legacy render payload (`transAttachments`, `transLocationItem`)
    /// from what the user just provided so existing UIKit screens keep working
    /// until T1.7 switches them to the Attachment model. The attachment rows and
    /// primitive location fields remain authoritative.
    private func mirrorLegacyPayload(on transaction: Transaction, images: [UIImage]?, item: MKMapItem?, clearsLocation: Bool) {
        var changed = false
        if let images = images {
            transaction.transAttachments = images as NSObject
            changed = true
        }
        if let item = item {
            transaction.transLocationItem = item
            transaction.transLocationKeyword = item.name
            changed = true
        } else if clearsLocation {
            transaction.transLocationItem = nil
            changed = true
        }
        if changed { _ = save() }
    }

    static func thumbBackgroundData(from color: UIColor) -> Data? {
        return try? NSKeyedArchiver.archivedData(withRootObject: color, requiringSecureCoding: true)
    }

    static func locationInfo(from item: MKMapItem?, manualName: String? = nil) -> LocationInfo? {
        if let item = item {
            let name = item.name ?? item.placemark.title ?? "Location"
            return LocationInfo(
                name: name,
                latitude: item.placemark.coordinate.latitude,
                longitude: item.placemark.coordinate.longitude
            )
        }
        if let manualName = manualName?.trimmingCharacters(in: .whitespacesAndNewlines), !manualName.isEmpty {
            return LocationInfo(name: manualName, latitude: nil, longitude: nil)
        }
        return nil
    }

    static func attachmentDrafts(from images: [UIImage]?) -> [AttachmentDraft] {
        guard let images = images else { return [] }
        return images.compactMap { image in
            guard let data = image.pngData() else { return nil }
            return AttachmentDraft(data: data, mimeType: "image/png", capturedAt: nil)
        }
    }
}
