//
//  ExchangeRateSnapshot.swift
//  Trallet
//
//  Immutable exchange-rate snapshot. The rate is expressed as home currency
//  units per one accounting-currency unit.
//

import Foundation

struct ExchangeRateSnapshot: Equatable {
    let homeCurrency: CurrencyMetadata
    let rate: Decimal
    let source: RateSource
    let capturedAt: Date?

    init(homeCurrency: CurrencyMetadata, rate: Decimal, source: RateSource, capturedAt: Date?) throws {
        guard !rate.isNaN, rate > 0 else { throw LedgerError.invalidRate }
        self.homeCurrency = homeCurrency
        self.rate = rate
        self.source = source
        self.capturedAt = capturedAt
    }

    /// Same-currency conversions must use exactly 1; other rates are invalid.
    func validate(forAccountingCurrency accountingCurrency: CurrencyMetadata) throws {
        if homeCurrency.code == accountingCurrency.code && rate != 1 {
            throw LedgerError.invalidRate
        }
    }

    /// Converts an amount into the snapshot's home currency using the stored
    /// immutable rate. Rounding happens once at the home currency scale.
    func homeAmount(for amount: Money) throws -> Money {
        try amount.converted(homePerUnit: rate, to: homeCurrency)
    }
}
