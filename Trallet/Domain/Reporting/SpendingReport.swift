//
//  SpendingReport.swift
//  Trallet
//
//  Foundation-only reporting models derived from one wallet's ledger.
//

import Foundation

/// A percentage derived from exact minor-unit amounts. Formatting stays here
/// so views never perform financial arithmetic.
struct ReportPercentage: Equatable {
    /// Percentage in 0...100, rounded once to two decimal places.
    let percent: Decimal
    /// Display-only fraction in 0...1 for bars and charts.
    let fraction: Double

    static func make(partMinorUnits: Int64, totalMinorUnits: Int64) -> ReportPercentage? {
        guard totalMinorUnits > 0, partMinorUnits >= 0 else { return nil }
        let ratio = Decimal(partMinorUnits) / Decimal(totalMinorUnits)
        let value = Money.rounded(ratio * 100, scale: 2)
        let fractionValue = min(1, max(0, NSDecimalNumber(decimal: ratio).doubleValue))
        return ReportPercentage(percent: value, fraction: fractionValue)
    }

    /// Localized percentage with up to two decimals and trailing zeros trimmed.
    func text(locale: Locale = .current) -> String {
        Self.formatter(locale: locale, fractionDigits: 2)
            .string(from: NSDecimalNumber(decimal: percent / 100))
            ?? "\(NSDecimalNumber(decimal: percent).stringValue)%"
    }

    /// Whole-percent text used for concise VoiceOver announcements.
    func spokenText(locale: Locale = .current) -> String {
        Self.formatter(locale: locale, fractionDigits: 0)
            .string(from: NSDecimalNumber(decimal: percent / 100))
            ?? "\(NSDecimalNumber(decimal: percent).stringValue)%"
    }

    private static func formatter(locale: Locale, fractionDigits: Int) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .percent
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = fractionDigits
        formatter.roundingMode = .halfUp
        return formatter
    }
}

struct SpendingCategoryRow: Equatable {
    /// Exact stored category label; custom and legacy names are preserved.
    let category: String
    let total: Money
    let percentage: ReportPercentage?
    let transactionCount: Int
}

struct SpendingDayRow: Equatable {
    /// Calendar start of day in the calendar used to build the report.
    let day: Date
    let total: Money
    let transactionCount: Int
}

enum HomeEquivalentUnavailableReason: Equatable {
    case noExpenses
    case noStoredRates
    case mixedHomeCurrencies([String])
    case invalidStoredSnapshot
    case conversionOverflow
}

/// Home-currency conversion coverage for expense entries only. Funding
/// snapshots are never included in spending conversion.
enum HomeCurrencyEquivalent: Equatable {
    case complete(homeCurrency: CurrencyMetadata, total: Money, convertedCount: Int, totalCount: Int)
    case partial(homeCurrency: CurrencyMetadata, subtotal: Money, convertedCount: Int, totalCount: Int)
    case unavailable(HomeEquivalentUnavailableReason)
}

struct SpendingReport: Equatable {
    let walletID: UUID
    let walletName: String
    let currency: CurrencyMetadata
    let isArchived: Bool

    /// Authoritative values from `LedgerCalculator`.
    let totalExpenses: Money
    let cashExpenses: Money
    let cardExpenses: Money
    let expenseCount: Int

    let categories: [SpendingCategoryRow]
    let days: [SpendingDayRow]
    let undatedExpenseTotal: Money
    let undatedExpenseCount: Int
    let homeEquivalent: HomeCurrencyEquivalent

    var hasExpenses: Bool {
        expenseCount > 0 && totalExpenses.minorUnits > 0
    }

    var cashPercentage: ReportPercentage? {
        ReportPercentage.make(partMinorUnits: cashExpenses.minorUnits, totalMinorUnits: totalExpenses.minorUnits)
    }

    var cardPercentage: ReportPercentage? {
        ReportPercentage.make(partMinorUnits: cardExpenses.minorUnits, totalMinorUnits: totalExpenses.minorUnits)
    }

    var datedExpenseTotal: Money {
        (try? totalExpenses.subtracting(undatedExpenseTotal)) ?? .zero(currency)
    }
}

enum SpendingReportError: Error, Equatable {
    case ledger(LedgerError)
    case inconsistentTotals
}
