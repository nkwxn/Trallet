//
//  SpendingReportCalculator.swift
//  Trallet
//
//  Pure, deterministic reporting for one wallet. Totals come from
//  LedgerCalculator; this type only derives category, day, payment-method and
//  stored-rate coverage views without touching presentation frameworks.
//

import Foundation

enum SpendingReportCalculator {
    static func report(
        wallet: WalletSnapshot,
        entries: [LedgerEntry],
        calendar: Calendar = .current
    ) throws -> SpendingReport {
        let summary: WalletFinancialSummary
        do {
            summary = try LedgerCalculator.summary(
                entries: entries,
                configuration: LedgerCalculator.WalletConfiguration(
                    currency: wallet.currency,
                    budget: nil,
                    cardLimit: nil,
                    cardLimitCurrency: nil
                )
            )
        } catch let error as LedgerError {
            throw SpendingReportError.ledger(error)
        }

        var categoryTotals: [String: Money] = [:]
        var categoryCounts: [String: Int] = [:]
        var dayTotals: [Date: Money] = [:]
        var dayCounts: [Date: Int] = [:]
        var undatedTotal = Money.zero(wallet.currency)
        var undatedCount = 0
        var expenseCount = 0

        for entry in entries where entry.kind.isExpense {
            if entry.amount.currency.code != wallet.currency.code {
                throw SpendingReportError.ledger(
                    .currencyMismatch(expected: wallet.currency.code, actual: entry.amount.currency.code)
                )
            }
            expenseCount += 1

            if let existing = categoryTotals[entry.category] {
                categoryTotals[entry.category] = try add(existing, entry.amount)
            } else {
                categoryTotals[entry.category] = entry.amount
            }
            categoryCounts[entry.category, default: 0] += 1

            if let date = entry.date {
                let day = calendar.startOfDay(for: date)
                if let existing = dayTotals[day] {
                    dayTotals[day] = try add(existing, entry.amount)
                } else {
                    dayTotals[day] = entry.amount
                }
                dayCounts[day, default: 0] += 1
            } else {
                undatedTotal = try add(undatedTotal, entry.amount)
                undatedCount += 1
            }
        }

        let categories = categoryTotals.map { category, total in
            SpendingCategoryRow(
                category: category,
                total: total,
                percentage: ReportPercentage.make(
                    partMinorUnits: total.minorUnits,
                    totalMinorUnits: summary.totalTripSpend.minorUnits
                ),
                transactionCount: categoryCounts[category, default: 0]
            )
        }.sorted { lhs, rhs in
            if lhs.total.minorUnits != rhs.total.minorUnits {
                return lhs.total.minorUnits > rhs.total.minorUnits
            }
            return lhs.category < rhs.category
        }

        let days = dayTotals.map { day, total in
            SpendingDayRow(
                day: day,
                total: total,
                transactionCount: dayCounts[day, default: 0]
            )
        }.sorted { $0.day < $1.day }

        try reconcile(
            summary: summary,
            categories: categories,
            days: days,
            undatedTotal: undatedTotal
        )

        return SpendingReport(
            walletID: wallet.id,
            walletName: wallet.name,
            currency: wallet.currency,
            isArchived: wallet.isArchived,
            totalExpenses: summary.totalTripSpend,
            cashExpenses: summary.cashExpenseTotal,
            cardExpenses: summary.cardSpend,
            expenseCount: expenseCount,
            categories: categories,
            days: days,
            undatedExpenseTotal: undatedTotal,
            undatedExpenseCount: undatedCount,
            homeEquivalent: homeEquivalent(
                entries: entries,
                currency: wallet.currency
            )
        )
    }

    // MARK: - Reconciliation

    private static func reconcile(
        summary: WalletFinancialSummary,
        categories: [SpendingCategoryRow],
        days: [SpendingDayRow],
        undatedTotal: Money
    ) throws {
        var categorySum = Money.zero(summary.totalTripSpend.currency)
        for row in categories {
            categorySum = try add(categorySum, row.total)
        }
        var daySum = Money.zero(summary.totalTripSpend.currency)
        for row in days {
            daySum = try add(daySum, row.total)
        }
        let datedAndUndated = try add(daySum, undatedTotal)
        let methodSum = try add(summary.cashExpenseTotal, summary.cardSpend)

        guard categorySum == summary.totalTripSpend,
              datedAndUndated == summary.totalTripSpend,
              methodSum == summary.totalTripSpend else {
            throw SpendingReportError.inconsistentTotals
        }
    }

    // MARK: - Home-currency coverage

    private static func homeEquivalent(
        entries: [LedgerEntry],
        currency: CurrencyMetadata
    ) -> HomeCurrencyEquivalent {
        let expenseEntries = entries.filter { $0.kind.isExpense }
        guard !expenseEntries.isEmpty else {
            return .unavailable(.noExpenses)
        }

        var convertedCount = 0
        var homeCurrency: CurrencyMetadata?
        var homeCurrencies: Set<String> = []
        var subtotal: Money?
        var sawInvalidSnapshot = false
        var sawOverflow = false

        for entry in expenseEntries {
            guard let snapshot = entry.rateSnapshot else { continue }
            do {
                try snapshot.validate(forAccountingCurrency: currency)
            } catch {
                sawInvalidSnapshot = true
                continue
            }
            do {
                let converted = try snapshot.homeAmount(for: entry.amount)
                if let existing = subtotal {
                    if existing.currency.code == converted.currency.code {
                        subtotal = try existing.adding(converted)
                    }
                } else {
                    subtotal = converted
                    homeCurrency = snapshot.homeCurrency
                }
                homeCurrencies.insert(snapshot.homeCurrency.code)
                convertedCount += 1
            } catch MoneyError.overflow {
                sawOverflow = true
            } catch {
                sawInvalidSnapshot = true
            }
        }

        if sawInvalidSnapshot {
            return .unavailable(.invalidStoredSnapshot)
        }
        if sawOverflow {
            return .unavailable(.conversionOverflow)
        }
        if homeCurrencies.count > 1 {
            return .unavailable(.mixedHomeCurrencies(homeCurrencies.sorted()))
        }
        guard let homeCurrency = homeCurrency, let subtotal = subtotal, convertedCount > 0 else {
            return .unavailable(.noStoredRates)
        }
        if convertedCount == expenseEntries.count {
            return .complete(
                homeCurrency: homeCurrency,
                total: subtotal,
                convertedCount: convertedCount,
                totalCount: expenseEntries.count
            )
        }
        return .partial(
            homeCurrency: homeCurrency,
            subtotal: subtotal,
            convertedCount: convertedCount,
            totalCount: expenseEntries.count
        )
    }

    // MARK: - Checked addition mapped to reporting errors

    private static func add(_ lhs: Money, _ rhs: Money) throws -> Money {
        do {
            return try lhs.adding(rhs)
        } catch MoneyError.overflow {
            throw SpendingReportError.ledger(.overflow)
        } catch MoneyError.currencyMismatch(let expected, let actual) {
            throw SpendingReportError.ledger(.currencyMismatch(expected: expected, actual: actual))
        } catch {
            throw SpendingReportError.inconsistentTotals
        }
    }
}
