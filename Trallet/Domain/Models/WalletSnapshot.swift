//
//  WalletSnapshot.swift
//  Trallet
//
//  Immutable domain snapshots and validated draft inputs shared by UIKit and
//  future SwiftUI features. Foundation-only.
//

import Foundation

// MARK: - Snapshots

struct LedgerEntry: Equatable {
    let id: UUID
    let kind: TransactionKind
    let amount: Money
    let category: String
    /// `nil` means the legacy record has no known date; it is never fabricated.
    let date: Date?
    let createdAt: Date?
    let updatedAt: Date?
    let paymentMethod: PaymentMethod?
    let notes: String?
    let rateSnapshot: ExchangeRateSnapshot?
    let location: LocationInfo?
    let attachmentIDs: [UUID]
    /// Set when legacy data could not be classified unambiguously.
    let hasAnomaly: Bool
}

struct WalletFinancialSummary: Equatable {
    let cashAvailable: Money
    let cashExpenseTotal: Money
    let cardSpend: Money
    let totalTripSpend: Money
    /// Top-ups only, matching the legacy status-card display (opening excluded).
    let incomeTotal: Money
    let budgetRemaining: Money?
    let overBudget: Bool
    let cardLimitRemaining: Money?
    let cardLimitIsReferenceOnly: Bool
}

struct WalletSnapshot: Equatable {
    let id: UUID
    let name: String
    let currency: CurrencyMetadata
    let creationDate: Date
    let updatedAt: Date
    let archivedAt: Date?
    let budget: Money?
    let homeCurrency: CurrencyMetadata?
    let defaultRate: ExchangeRateSnapshot?
    let cardLimit: Money?
    let cardLimitCurrency: CurrencyMetadata?
    let summary: WalletFinancialSummary

    var isArchived: Bool { archivedAt != nil }

    var cardLimitIsReferenceOnly: Bool {
        guard let cardLimit = cardLimit else { return false }
        return cardLimit.currency.code != currency.code
    }
}

struct TransactionSnapshot: Equatable {
    let id: UUID
    let walletID: UUID
    let kind: TransactionKind
    let amount: Money
    let category: String
    let date: Date?
    let createdAt: Date?
    let updatedAt: Date?
    let paymentMethod: PaymentMethod?
    let notes: String?
    let rateSnapshot: ExchangeRateSnapshot?
    let location: LocationInfo?
    let attachmentIDs: [UUID]
}

// MARK: - Drafts

struct WalletDraft {
    /// Stable identity for duplicate-submission protection.
    let operationID: UUID
    let name: String
    let currency: CurrencyMetadata
    let openingBalance: Money
    let homeCurrency: CurrencyMetadata?
    let defaultRate: ExchangeRateSnapshot?
    let cardLimit: Money?
    let cardLimitCurrency: CurrencyMetadata?
    let thumbText: String
    let thumbBackgroundData: Data?
    let createdAt: Date

    init(
        operationID: UUID = UUID(),
        name: String,
        currency: CurrencyMetadata,
        openingBalance: Money,
        homeCurrency: CurrencyMetadata? = nil,
        defaultRate: ExchangeRateSnapshot? = nil,
        cardLimit: Money? = nil,
        cardLimitCurrency: CurrencyMetadata? = nil,
        thumbText: String = "",
        thumbBackgroundData: Data? = nil,
        createdAt: Date = Date()
    ) {
        self.operationID = operationID
        self.name = name
        self.currency = currency
        self.openingBalance = openingBalance
        self.homeCurrency = homeCurrency
        self.defaultRate = defaultRate
        self.cardLimit = cardLimit
        self.cardLimitCurrency = cardLimitCurrency
        self.thumbText = thumbText
        self.thumbBackgroundData = thumbBackgroundData
        self.createdAt = createdAt
    }
}

struct AttachmentDraft: Equatable {
    let data: Data
    let mimeType: String
    let capturedAt: Date?
}

struct TransactionDraft {
    /// Stable identity for duplicate-submission protection.
    let operationID: UUID
    let walletID: UUID
    let kind: TransactionKind
    let amount: Money
    let category: String
    let date: Date?
    let paymentMethod: PaymentMethod?
    let notes: String?
    let rateSnapshot: ExchangeRateSnapshot?
    let location: LocationInfo?
    let attachments: [AttachmentDraft]
    /// True when `attachments` replaces the stored set; false appends new
    /// attachments only and keeps untouched ones (legacy nil-means-unchanged).
    let replacesAttachments: Bool

    init(
        operationID: UUID = UUID(),
        walletID: UUID,
        kind: TransactionKind,
        amount: Money,
        category: String,
        date: Date?,
        paymentMethod: PaymentMethod? = nil,
        notes: String? = nil,
        rateSnapshot: ExchangeRateSnapshot? = nil,
        location: LocationInfo? = nil,
        attachments: [AttachmentDraft] = [],
        replacesAttachments: Bool = false
    ) {
        self.operationID = operationID
        self.walletID = walletID
        self.kind = kind
        self.amount = amount
        self.category = category
        self.date = date
        self.paymentMethod = paymentMethod
        self.notes = notes
        self.rateSnapshot = rateSnapshot
        self.location = location
        self.attachments = attachments
        self.replacesAttachments = replacesAttachments
    }
}

struct WalletMetadataUpdate {
    let name: String
    let thumbText: String
    let thumbBackgroundData: Data?
}
