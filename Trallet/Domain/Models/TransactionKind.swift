//
//  TransactionKind.swift
//  Trallet
//
//  Domain vocabulary for ledger entries. Foundation-only.
//

import Foundation

/// Financial meaning of a ledger entry. Legacy `Income`/`Expense` strings are
/// mapped to these kinds by the persistence layer, never the reverse.
enum TransactionKind: String, CaseIterable, Equatable {
    case openingBalance
    case topUp
    case cashExpense
    case cardExpense

    /// Opening balances and top-ups are funding: they add cash and never count
    /// as spending or income.
    var isFunding: Bool {
        self == .openingBalance || self == .topUp
    }

    var isExpense: Bool { !isFunding }
}

enum PaymentMethod: String, Equatable {
    case cash
    case card

    var displayName: String {
        switch self {
        case .cash:
            return NSLocalizedString("Cash", comment: "Payment method: cash")
        case .card:
            return NSLocalizedString("Credit Card", comment: "Payment method: credit card")
        }
    }

    /// Maps legacy persisted payment-method strings to their localized label.
    static func localizedDisplayName(forPersisted value: String) -> String {
        switch value {
        case "Cash":
            return PaymentMethod.cash.displayName
        case "Credit Card":
            return PaymentMethod.card.displayName
        default:
            return value
        }
    }

    /// Funding entries are always cash-funded.
    static func forKind(_ kind: TransactionKind) -> PaymentMethod? {
        switch kind {
        case .cashExpense: return .cash
        case .cardExpense: return .card
        case .openingBalance, .topUp: return nil
        }
    }
}

enum RateSource: String, Equatable {
    /// User-entered rate (Phase 1 MVP policy).
    case manual
}

struct LocationInfo: Equatable {
    let name: String
    let latitude: Double?
    let longitude: Double?

    /// A coordinate pair must be present together and within valid ranges.
    /// Incomplete legacy location data is preserved as a name-only value.
    init?(name: String, latitude: Double?, longitude: Double?) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch (latitude, longitude) {
        case let (latitude?, longitude?):
            guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
            self.name = trimmed
            self.latitude = latitude
            self.longitude = longitude
        case (nil, nil):
            self.name = trimmed
            self.latitude = nil
            self.longitude = nil
        default:
            return nil
        }
    }
}

enum LedgerError: Error, Equatable {
    case currencyMismatch(expected: String, actual: String)
    case overflow
    case invalidRate
    case archivedWalletReadOnly
    case invalidBudgetCurrency
    case invalidCardLimitCurrency
}
