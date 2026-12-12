//
//  ManagedMapper.swift
//  Trallet
//
//  Maps managed objects to immutable domain snapshots and keeps the legacy
//  Double cache fields derived from the authoritative ledger values.
//

import CoreData
import Foundation

enum ManagedMapper {
    // MARK: - Currency and legacy detection

    static func currency(for wallet: Wallet) -> CurrencyMetadata? {
        guard let code = wallet.walletBaseCurrency else { return nil }
        return CurrencyMetadata(code: code)
    }

    static func cardLimit(for wallet: Wallet, currency: CurrencyMetadata) -> Money? {
        guard wallet.primitiveValue(forKey: "cardLimitMinor") != nil else { return nil }
        let limitCurrency = wallet.cardLimitCurrencyCode.flatMap(CurrencyMetadata.init) ?? currency
        return Money(minorUnits: wallet.cardLimitMinor, currency: limitCurrency)
    }

    static func budget(for wallet: Wallet) -> Money? {
        guard wallet.primitiveValue(forKey: "budgetMinor") != nil else { return nil }
        guard let currency = currency(for: wallet) else { return nil }
        return Money(minorUnits: wallet.budgetMinor, currency: currency)
    }

    static func defaultRate(for wallet: Wallet) -> ExchangeRateSnapshot? {
        guard let code = wallet.homeCurrencyCode,
              let rate = wallet.defaultHomeRate,
              wallet.primitiveValue(forKey: "homeCurrencyScale") != nil else { return nil }
        guard let home = CurrencyMetadata(code: code, scale: wallet.homeCurrencyScale) else { return nil }
        let source = wallet.defaultRateSource.flatMap { RateSource(rawValue: $0) } ?? .manual
        return try? ExchangeRateSnapshot(
            homeCurrency: home,
            rate: rate.decimalValue,
            source: source,
            capturedAt: wallet.defaultRateAt
        )
    }

    // MARK: - Entries

    static func ledgerEntry(from transaction: Transaction, walletCurrency: CurrencyMetadata) -> LedgerEntry? {
        let kind: TransactionKind
        if let raw = transaction.kind, let parsed = TransactionKind(rawValue: raw) {
            kind = parsed
        } else {
            let classification = StoreBackfiller.classify(
                type: transaction.transType,
                category: transaction.transCategory ?? "",
                paymentMethod: transaction.transPaymentMethod
            )
            kind = classification.kind
        }

        let amount: Money
        if transaction.primitiveValue(forKey: "amountMinor") != nil {
            amount = Money(minorUnits: transaction.amountMinor, currency: walletCurrency)
        } else {
            amount = Money.legacy(transaction.transAmount, currency: walletCurrency).money
        }

        let method = transaction.paymentMethod.flatMap(PaymentMethod.init(rawValue:))
            ?? PaymentMethod.forKind(kind)

        let attachmentIDs = (transaction.attachments as? Set<Attachment> ?? [])
            .sorted { $0.sortOrder < $1.sortOrder }
            .compactMap { $0.id }

        return LedgerEntry(
            id: transaction.id ?? UUID(),
            kind: kind,
            amount: amount,
            category: transaction.transCategory ?? "",
            date: transaction.transDateTime,
            createdAt: transaction.createdAt,
            updatedAt: transaction.updatedAt,
            paymentMethod: method,
            notes: transaction.transNotes,
            rateSnapshot: rateSnapshot(from: transaction),
            location: location(from: transaction),
            attachmentIDs: attachmentIDs,
            hasAnomaly: false
        )
    }

    static func ledgerEntries(for wallet: Wallet) -> [LedgerEntry] {
        guard let currency = currency(for: wallet) else { return [] }
        let transactions = wallet.transactions?.allObjects as? [Transaction] ?? []
        return transactions.compactMap { ledgerEntry(from: $0, walletCurrency: currency) }
    }

    static func rateSnapshot(from transaction: Transaction) -> ExchangeRateSnapshot? {
        guard let code = transaction.homeCurrencyCode,
              let rate = transaction.homeRate,
              transaction.primitiveValue(forKey: "homeCurrencyScale") != nil else { return nil }
        guard let home = CurrencyMetadata(code: code, scale: transaction.homeCurrencyScale) else { return nil }
        let source = transaction.homeRateSource.flatMap { RateSource(rawValue: $0) } ?? .manual
        return try? ExchangeRateSnapshot(
            homeCurrency: home,
            rate: rate.decimalValue,
            source: source,
            capturedAt: transaction.homeRateAt
        )
    }

    static func location(from transaction: Transaction) -> LocationInfo? {
        let latitude: Double? = transaction.primitiveValue(forKey: "latitude") != nil ? transaction.latitude : nil
        let longitude: Double? = transaction.primitiveValue(forKey: "longitude") != nil ? transaction.longitude : nil
        if let name = transaction.locationName, !name.isEmpty,
           let info = LocationInfo(name: name, latitude: latitude, longitude: longitude) {
            return info
        }
        if let keyword = transaction.transLocationKeyword, !keyword.isEmpty {
            return LocationInfo(name: keyword, latitude: nil, longitude: nil)
        }
        return nil
    }

    /// Applies an explicitly chosen rate snapshot (new entries or an explicit
    /// rate edit). Existing snapshots are never replaced implicitly.
    static func applyHomeSnapshot(
        _ snapshot: ExchangeRateSnapshot?,
        to transaction: Transaction,
        amount: Money
    ) throws {
        guard let snapshot = snapshot else {
            transaction.homeCurrencyCode = nil
            transaction.homeCurrencyScale = 0
            transaction.primitiveSetNil(forKey: "homeCurrencyScale")
            transaction.homeRate = nil
            transaction.homeRateAt = nil
            transaction.homeRateSource = nil
            transaction.homeAmountMinor = 0
            transaction.primitiveSetNil(forKey: "homeAmountMinor")
            return
        }
        try snapshot.validate(forAccountingCurrency: amount.currency)
        let homeAmount = try snapshot.homeAmount(for: amount)
        transaction.homeCurrencyCode = snapshot.homeCurrency.code
        transaction.homeCurrencyScale = snapshot.homeCurrency.scale
        transaction.homeRate = NSDecimalNumber(decimal: snapshot.rate)
        transaction.homeRateAt = snapshot.capturedAt
        transaction.homeRateSource = snapshot.source.rawValue
        transaction.homeAmountMinor = homeAmount.minorUnits
    }

    // MARK: - Snapshots

    static func walletSnapshot(for wallet: Wallet) throws -> WalletSnapshot {
        guard let currency = currency(for: wallet) else {
            throw RepositoryError.validation(.unsupportedCurrency)
        }
        let entries = ledgerEntries(for: wallet)
        let limit = cardLimit(for: wallet, currency: currency)
        let summary = try LedgerCalculator.summary(
            entries: entries,
            configuration: LedgerCalculator.WalletConfiguration(
                currency: currency,
                budget: budget(for: wallet),
                cardLimit: limit,
                cardLimitCurrency: limit?.currency
            )
        )
        return WalletSnapshot(
            id: wallet.id ?? UUID(),
            name: wallet.walletName ?? "",
            currency: currency,
            creationDate: wallet.walletCreationDate ?? Date(timeIntervalSinceReferenceDate: 0),
            updatedAt: wallet.updatedAt ?? wallet.walletCreationDate ?? Date(timeIntervalSinceReferenceDate: 0),
            archivedAt: wallet.archivedAt,
            budget: budget(for: wallet),
            homeCurrency: wallet.homeCurrencyCode.flatMap(CurrencyMetadata.init),
            defaultRate: defaultRate(for: wallet),
            cardLimit: limit,
            cardLimitCurrency: limit?.currency,
            summary: summary
        )
    }

    static func transactionSnapshot(for transaction: Transaction, walletCurrency: CurrencyMetadata) throws -> TransactionSnapshot {
        guard let entry = ledgerEntry(from: transaction, walletCurrency: walletCurrency) else {
            throw RepositoryError.validation(.unsupportedCurrency)
        }
        return TransactionSnapshot(
            id: entry.id,
            walletID: (transaction.parentWallet?.id) ?? UUID(),
            kind: entry.kind,
            amount: entry.amount,
            category: entry.category,
            date: entry.date,
            createdAt: entry.createdAt,
            updatedAt: entry.updatedAt,
            paymentMethod: entry.paymentMethod,
            notes: entry.notes,
            rateSnapshot: entry.rateSnapshot,
            location: entry.location,
            attachmentIDs: entry.attachmentIDs
        )
    }

    // MARK: - Legacy cache reconciliation

    /// Recomputes the legacy cached Double totals from the authoritative values.
    /// Returns `false` when the wallet currency is unknown and nothing was written.
    @discardableResult
    static func reconcileLegacyTotals(for wallet: Wallet) -> Bool {
        guard let currency = currency(for: wallet) else { return false }
        let transactions = wallet.transactions?.allObjects as? [Transaction] ?? []

        var funding = Money.zero(currency)
        var topUps = Money.zero(currency)
        var cash = Money.zero(currency)
        var card = Money.zero(currency)

        do {
            for transaction in transactions {
                let kind: TransactionKind
                if let raw = transaction.kind, let parsed = TransactionKind(rawValue: raw) {
                    kind = parsed
                } else {
                    kind = StoreBackfiller.classify(
                        type: transaction.transType,
                        category: transaction.transCategory ?? "",
                        paymentMethod: transaction.transPaymentMethod
                    ).kind
                }
                let amount: Money
                if transaction.primitiveValue(forKey: "amountMinor") != nil {
                    amount = Money(minorUnits: transaction.amountMinor, currency: currency)
                } else {
                    amount = Money.legacy(transaction.transAmount, currency: currency).money
                }
                switch kind {
                case .openingBalance:
                    funding = try funding.adding(amount)
                case .topUp:
                    funding = try funding.adding(amount)
                    topUps = try topUps.adding(amount)
                case .cashExpense:
                    cash = try cash.adding(amount)
                case .cardExpense:
                    card = try card.adding(amount)
                }
            }
            let balance = try funding.subtracting(cash)
            wallet.walletBaseBalance = decimalDouble(balance)
            wallet.walletCashTotalIncome = decimalDouble(topUps)
            wallet.walletCashTotalExpense = decimalDouble(cash)
            wallet.walletCreditCardExpense = decimalDouble(card)
            return true
        } catch {
            return false
        }
    }

    static func decimalDouble(_ money: Money) -> Double {
        NSDecimalNumber(decimal: money.majorUnits).doubleValue
    }
}

private extension NSManagedObject {
    func primitiveSetNil(forKey key: String) {
        setPrimitiveValue(nil, forKey: key)
    }
}
