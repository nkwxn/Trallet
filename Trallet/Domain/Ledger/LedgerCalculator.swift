//
//  LedgerCalculator.swift
//  Trallet
//
//  The single authoritative financial calculation layer. Pure and deterministic:
//  summaries always derive from ledger entries, never from cached totals.
//

import Foundation

enum LedgerCalculator {
    struct WalletConfiguration {
        let currency: CurrencyMetadata
        let budget: Money?
        let cardLimit: Money?
        let cardLimitCurrency: CurrencyMetadata?
    }

    /// Computes the authoritative summary for one wallet.
    ///
    /// - Opening balances and top-ups are funding: cash in, never spend or income.
    /// - Card expenses increase card spend and total trip spend but never reduce cash.
    /// - Card limits are never cash funding.
    /// - Missing budgets or limits are `nil`, not zero.
    /// - Negative cash and budget overruns are valid recorded states.
    static func summary(
        entries: [LedgerEntry],
        configuration: WalletConfiguration
    ) throws -> WalletFinancialSummary {
        let currency = configuration.currency
        var funding = Money.zero(currency)
        var topUps = Money.zero(currency)
        var cashExpenses = Money.zero(currency)
        var cardExpenses = Money.zero(currency)

        for entry in entries {
            guard entry.amount.currency.code == currency.code else {
                throw LedgerError.currencyMismatch(expected: currency.code, actual: entry.amount.currency.code)
            }
            switch entry.kind {
            case .openingBalance:
                funding = try add(funding, entry.amount)
            case .topUp:
                funding = try add(funding, entry.amount)
                topUps = try add(topUps, entry.amount)
            case .cashExpense:
                cashExpenses = try add(cashExpenses, entry.amount)
            case .cardExpense:
                cardExpenses = try add(cardExpenses, entry.amount)
            }
        }

        let cashAvailable = try subtract(funding, cashExpenses)
        let totalTripSpend = try add(cashExpenses, cardExpenses)

        var budgetRemaining: Money?
        var overBudget = false
        if let budget = configuration.budget {
            guard budget.currency.code == currency.code else {
                throw LedgerError.invalidBudgetCurrency
            }
            budgetRemaining = try subtract(budget, totalTripSpend)
            overBudget = totalTripSpend.minorUnits > budget.minorUnits
        }

        var cardLimitRemaining: Money?
        var referenceOnly = false
        if let limit = configuration.cardLimit {
            let limitCode = configuration.cardLimitCurrency?.code ?? limit.currency.code
            if limitCode == currency.code {
                guard limit.currency.code == currency.code else {
                    throw LedgerError.invalidCardLimitCurrency
                }
                cardLimitRemaining = try subtract(limit, cardExpenses)
            } else {
                referenceOnly = true
            }
        }

        return WalletFinancialSummary(
            cashAvailable: cashAvailable,
            cashExpenseTotal: cashExpenses,
            cardSpend: cardExpenses,
            totalTripSpend: totalTripSpend,
            incomeTotal: topUps,
            budgetRemaining: budgetRemaining,
            overBudget: overBudget,
            cardLimitRemaining: cardLimitRemaining,
            cardLimitIsReferenceOnly: referenceOnly
        )
    }

    // MARK: - Checked arithmetic mapped to ledger errors

    private static func add(_ lhs: Money, _ rhs: Money) throws -> Money {
        do {
            return try lhs.adding(rhs)
        } catch MoneyError.overflow {
            throw LedgerError.overflow
        } catch MoneyError.currencyMismatch(let expected, let actual) {
            throw LedgerError.currencyMismatch(expected: expected, actual: actual)
        }
    }

    private static func subtract(_ lhs: Money, _ rhs: Money) throws -> Money {
        do {
            return try lhs.subtracting(rhs)
        } catch MoneyError.overflow {
            throw LedgerError.overflow
        } catch MoneyError.currencyMismatch(let expected, let actual) {
            throw LedgerError.currencyMismatch(expected: expected, actual: actual)
        }
    }
}
