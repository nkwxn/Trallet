//
//  BudgetProgress.swift
//  Trallet
//
//  Presentation math derived from authoritative ledger values. Kept outside
//  views so ratios, clamping and spoken percentages are testable. No monetary
//  arithmetic happens here: amounts come from WalletFinancialSummary as-is.
//

import Foundation

struct BudgetProgress: Equatable {
    enum Status: Equatable {
        case onTrack
        case fullyConsumed
        case exceeded
    }

    let budget: Money
    let totalTripSpend: Money
    /// Authoritative remaining value from the ledger summary (negative when over budget).
    let budgetRemaining: Money
    let status: Status
    /// Actual usage percentage rounded once to two decimals (e.g. 112.5).
    let percentUsed: Decimal

    /// Returns nil when the budget and summary are inconsistent (no remaining
    /// value, non-positive budget or mismatched currency). Callers treat that
    /// as "no budget" rather than inventing values.
    init?(budget: Money, summary: WalletFinancialSummary) {
        guard budget.minorUnits > 0,
              summary.totalTripSpend.currency.code == budget.currency.code,
              let remaining = summary.budgetRemaining,
              remaining.currency.code == budget.currency.code else {
            return nil
        }
        self.budget = budget
        self.totalTripSpend = summary.totalTripSpend
        self.budgetRemaining = remaining
        if remaining.minorUnits > 0 {
            status = .onTrack
        } else if remaining.minorUnits == 0 {
            status = .fullyConsumed
        } else {
            status = .exceeded
        }
        let ratio = Decimal(summary.totalTripSpend.minorUnits) / Decimal(budget.minorUnits) * 100
        percentUsed = Money.rounded(ratio, scale: 2)
    }

    /// Visual fill in 0...1. Clamps the progress bar only; `percentUsed`,
    /// `budgetRemaining` and `overBudgetAmount` always keep the exact values.
    var visualProgress: Double {
        let value = (NSDecimalNumber(decimal: percentUsed).doubleValue) / 100
        return min(1, max(0, value))
    }

    var overBudgetAmount: Money? {
        guard status == .exceeded else { return nil }
        return try? budgetRemaining.negated()
    }

    // MARK: - Display text

    /// Localized percentage with up to two decimals and trailing zeros
    /// trimmed, e.g. "31.25%", "32.5%", "20%".
    func percentText(locale: Locale = .current) -> String {
        Self.percentFormatter(locale: locale, fractionDigits: 2).string(from: Self.fraction(percentUsed))
            ?? "\(NSDecimalNumber(decimal: percentUsed).stringValue)%"
    }

    /// Whole-percent text used for VoiceOver so announcements stay concise.
    func spokenPercentText(locale: Locale = .current) -> String {
        Self.percentFormatter(locale: locale, fractionDigits: 0).string(from: Self.fraction(percentUsed))
            ?? "\(NSDecimalNumber(decimal: percentUsed).stringValue)%"
    }

    private static func fraction(_ percent: Decimal) -> NSDecimalNumber {
        NSDecimalNumber(decimal: percent / 100)
    }

    private static func percentFormatter(locale: Locale, fractionDigits: Int) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .percent
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = fractionDigits
        formatter.roundingMode = .halfUp
        return formatter
    }
}
