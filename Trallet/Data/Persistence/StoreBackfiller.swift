//
//  StoreBackfiller.swift
//  Trallet
//
//  One-time, idempotent backfill of the versioned schema. Runs once per store,
//  guarded by store metadata, and never invents financial values.
//

import CoreData
import Foundation
import MapKit

struct MigrationReport: Equatable {
    let walletCount: Int
    let transactionCount: Int
    let precisionLossCount: Int
    let anomalyCount: Int
    let duplicateOpeningCount: Int
    let unknownDateCount: Int
}

enum BackfillError: Error, Equatable {
    case validationFailed(String)
}

enum StoreBackfiller {
    /// Result of classifying a legacy row.
    struct Classification {
        let kind: TransactionKind
        let paymentMethod: PaymentMethod?
        let anomaly: Bool
    }

    /// Legacy string mapping verified against the Phase 0 audit:
    /// a missing payment method on an income row is the funding convention;
    /// a missing method on an expense row is treated as cash (T-18).
    static func classify(type: String?, category: String?, paymentMethod: String?) -> Classification {
        switch type {
        case "Income":
            if category == "Opening Balance" {
                return Classification(kind: .openingBalance, paymentMethod: nil, anomaly: false)
            }
            if paymentMethod == "Credit Card" {
                // Legacy divergence: card-funded income never affected card spend.
                return Classification(kind: .topUp, paymentMethod: nil, anomaly: true)
            }
            return Classification(kind: .topUp, paymentMethod: nil, anomaly: false)
        case "Expense":
            if category == "Opening Balance" {
                return Classification(kind: .cashExpense, paymentMethod: .cash, anomaly: true)
            }
            switch paymentMethod {
            case "Credit Card":
                return Classification(kind: .cardExpense, paymentMethod: .card, anomaly: false)
            case "Cash", nil:
                return Classification(kind: .cashExpense, paymentMethod: .cash, anomaly: false)
            default:
                return Classification(kind: .cashExpense, paymentMethod: .cash, anomaly: true)
            }
        default:
            // Legacy totals summed unknown types as cash expenses.
            return Classification(kind: .cashExpense, paymentMethod: .cash, anomaly: true)
        }
    }

    /// Runs the backfill if the store has not been backfilled yet. Returns the
    /// report on first run and `nil` on later launches.
    @discardableResult
    static func runIfNeeded(container: NSPersistentContainer) throws -> MigrationReport? {
        let report = try runCoreBackfillIfNeeded(container: container)
        try runMediaMigrationIfNeeded(container: container)
        return report
    }

    private static func runCoreBackfillIfNeeded(container: NSPersistentContainer) throws -> MigrationReport? {
        guard let store = container.persistentStoreCoordinator.persistentStores.first,
              let storeURL = store.url else { return nil }

        let markerURL = StoreMigrator.backfillMarkerURL(forStoreAt: storeURL)
        let context = container.viewContext

        if FileManager.default.fileExists(atPath: markerURL.path),
           !hasUnassignedIdentifiers(in: context) {
            return nil
        }

        let wallets = try context.fetch(Wallet.fetchRequest())
        let transactions = try context.fetch(Transaction.fetchRequest())

        var precisionLoss = 0
        var anomalies = 0
        var duplicates = 0
        var unknownDates = 0

        for wallet in wallets {
            if wallet.id == nil { wallet.id = UUID() }
            var walletCurrency: CurrencyMetadata?
            if let code = wallet.walletBaseCurrency {
                walletCurrency = CurrencyMetadata(code: code)
                if let currency = walletCurrency {
                    wallet.currencyScale = currency.scale
                } else {
                    anomalies += 1
                }
            } else {
                anomalies += 1
            }
            if wallet.updatedAt == nil { wallet.updatedAt = wallet.walletCreationDate }

            if wallet.primitiveValue(forKey: "cardLimitMinor") == nil,
               wallet.walletCreditCardCurrency != nil,
               let limitCurrency = wallet.walletCreditCardCurrency.flatMap(CurrencyMetadata.init) ?? walletCurrency {
                let converted = Money.legacy(wallet.walletCreditCardLimit, currency: limitCurrency)
                wallet.cardLimitMinor = converted.money.minorUnits
                if converted.precisionLoss { precisionLoss += 1 }
                wallet.cardLimitCurrencyCode = limitCurrency.code
            }
        }

        var openingCounts: [NSManagedObjectID: Int] = [:]
        for transaction in transactions {
            if transaction.id == nil { transaction.id = UUID() }

            guard let wallet = transaction.parentWallet else {
                anomalies += 1 // preserved but inert: no wallet means no currency
                continue
            }
            guard let code = wallet.walletBaseCurrency,
                  let currency = CurrencyMetadata(code: code) else {
                anomalies += 1
                continue
            }

            let classification = classify(
                type: transaction.transType,
                category: transaction.transCategory,
                paymentMethod: transaction.transPaymentMethod
            )
            transaction.kind = classification.kind.rawValue
            transaction.paymentMethod = classification.paymentMethod?.rawValue
            if classification.anomaly { anomalies += 1 }

            let converted = Money.legacy(transaction.transAmount, currency: currency)
            transaction.amountMinor = converted.money.minorUnits
            if converted.precisionLoss { precisionLoss += 1 }
            transaction.currencyCode = currency.code
            transaction.currencyScale = currency.scale

            if transaction.createdAt == nil { transaction.createdAt = transaction.transDateTime }
            if transaction.updatedAt == nil { transaction.updatedAt = transaction.transDateTime }
            if transaction.transDateTime == nil { unknownDates += 1 }

            if classification.kind == .openingBalance {
                openingCounts[wallet.objectID, default: 0] += 1
            }
        }

        for (_, count) in openingCounts where count > 1 {
            duplicates += count - 1
        }

        reconcileLegacyTotals(wallets: wallets, anomalies: &anomalies)

        // Validate before saving so a failure rolls back only this backfill.
        for wallet in wallets {
            guard wallet.id != nil else { throw BackfillError.validationFailed("wallet identity missing") }
        }
        for transaction in transactions where transaction.parentWallet != nil {
            guard transaction.id != nil,
                  transaction.kind != nil,
                  transaction.primitiveValue(forKey: "amountMinor") != nil,
                  transaction.currencyCode != nil else {
                throw BackfillError.validationFailed("transaction fields missing")
            }
        }

        if context.hasChanges {
            do {
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
        }

        try Data().write(to: markerURL, options: .atomic)

        return MigrationReport(
            walletCount: wallets.count,
            transactionCount: transactions.count,
            precisionLossCount: precisionLoss,
            anomalyCount: anomalies,
            duplicateOpeningCount: duplicates,
            unknownDateCount: unknownDates
        )
    }

    /// Recomputes legacy cached totals from the transactions themselves through
    /// the shared mapper (single reconciliation implementation).
    private static func reconcileLegacyTotals(wallets: [Wallet], anomalies: inout Int) {
        for wallet in wallets where ManagedMapper.reconcileLegacyTotals(for: wallet) == false {
            // Unknown currency or unrepresentable sums: preserve recorded values.
            anomalies += 1
        }
    }

    private static func hasUnassignedIdentifiers(in context: NSManagedObjectContext) -> Bool {
        let walletRequest = NSFetchRequest<Wallet>(entityName: "Wallet")
        walletRequest.predicate = NSPredicate(format: "id == nil")
        let transactionRequest = NSFetchRequest<Transaction>(entityName: "Transaction")
        transactionRequest.predicate = NSPredicate(format: "id == nil")
        let walletCount = (try? context.count(for: walletRequest)) ?? 0
        let transactionCount = (try? context.count(for: transactionRequest)) ?? 0
        return walletCount > 0 || transactionCount > 0
    }

    // MARK: - Media and location migration (repeatable, idempotent)

    private static func runMediaMigrationIfNeeded(container: NSPersistentContainer) throws {
        guard let store = container.persistentStoreCoordinator.persistentStores.first,
              let storeURL = store.url else { return }
        let markerURL = StoreMigrator.mediaMarkerURL(forStoreAt: storeURL)
        if FileManager.default.fileExists(atPath: markerURL.path) { return }

        let context = container.viewContext
        let transactions = try context.fetch(Transaction.fetchRequest())
        var migratedAttachments = 0
        var migratedLocations = 0

        for transaction in transactions {
            if transaction.locationName == nil,
               let item = transaction.transLocationItem as? MKMapItem {
                let name = item.name ?? item.placemark.title
                if let name = name, !name.isEmpty {
                    transaction.locationName = name
                    let coordinate = item.placemark.coordinate
                    if (-90...90).contains(coordinate.latitude), (-180...180).contains(coordinate.longitude) {
                        transaction.latitude = coordinate.latitude
                        transaction.longitude = coordinate.longitude
                    }
                    migratedLocations += 1
                }
            }

            let existing = transaction.attachments as? Set<Attachment> ?? []
            if existing.isEmpty,
               let images = transaction.transAttachments as? [UIImage],
               !images.isEmpty {
                for (index, image) in images.enumerated() {
                    guard let data = image.pngData() else { continue }
                    let attachment = NSEntityDescription.insertNewObject(forEntityName: "Attachment", into: context) as? Attachment
                    attachment?.id = UUID()
                    attachment?.transaction = transaction
                    attachment?.content = data
                    attachment?.mimeType = "image/png"
                    attachment?.createdAt = transaction.transDateTime ?? transaction.createdAt
                    attachment?.sortOrder = Int16(index)
                    migratedAttachments += 1
                }
            }
        }

        if context.hasChanges {
            do {
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
        }
        try Data().write(to: markerURL, options: .atomic)
        AppLog.media.info("Media migration finished: attachments \(migratedAttachments, privacy: .public), locations \(migratedLocations, privacy: .public)")
    }
}
