//
//  MoneyFormatter.swift
//  Trallet
//
//  Locale-aware money formatting, kept separate from arithmetic.
//

import Foundation

struct MoneyFormatter {
    let locale: Locale

    init(locale: Locale = .current) {
        self.locale = locale
    }

    /// Formats an amount at the currency's persisted scale, e.g. `USD 1,234.56`.
    /// Matches the legacy display shape (`CODE amount`) so existing screens and
    /// assertions stay stable.
    func string(from money: Money, includesCurrencyCode: Bool = true) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = Int(money.currency.scale)
        formatter.maximumFractionDigits = Int(money.currency.scale)
        let amount = formatter.string(from: NSDecimalNumber(decimal: money.majorUnits))
            ?? NSDecimalNumber(decimal: money.majorUnits).stringValue
        guard includesCurrencyCode else { return amount }
        return "\(money.currency.code) \(amount)"
    }

    /// Editable amount text at the currency's scale without the currency code,
    /// e.g. `1,234.56`. Round-trips through `Money.parse` in the same locale.
    func editableString(from money: Money) -> String {
        string(from: money, includesCurrencyCode: false)
    }

    /// VoiceOver-friendly spoken form that keeps the currency code explicit.
    func accessibilityString(from money: Money) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = Int(money.currency.scale)
        formatter.maximumFractionDigits = Int(money.currency.scale)
        let amount = formatter.string(from: NSDecimalNumber(decimal: money.majorUnits))
            ?? NSDecimalNumber(decimal: money.majorUnits).stringValue
        return "\(amount) \(money.currency.code)"
    }
}
