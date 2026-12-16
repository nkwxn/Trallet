//
//  AppMoneyAdapter.swift
//  Trallet
//
//  UIKit-side formatting adapters so existing cells share the same locale-aware
//  money formatting as SwiftUI. Formatting only; never arithmetic.
//

import UIKit

enum AppMoneyAdapter {
    static func apply(_ label: UILabel, money: Money, monospacedDigits: Bool = true) {
        label.text = MoneyFormatter(locale: .current).string(from: money)
        label.font = AppTypography.uiFont(.body, weight: .semibold, scaledForMoney: monospacedDigits)
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityLabel = MoneyFormatter(locale: .current).accessibilityString(from: money)
    }

    /// Formats a legacy Double-boundary value at the wallet scale without new
    /// floating-point arithmetic in the presentation layer.
    static func format(legacyAmount: Double, currency: CurrencyMetadata, includesCode: Bool = true) -> String {
        let money = Money.legacy(legacyAmount, currency: currency).money
        return MoneyFormatter(locale: .current).string(from: money, includesCurrencyCode: includesCode)
    }

    static func accessibilityString(legacyAmount: Double, currency: CurrencyMetadata) -> String {
        let money = Money.legacy(legacyAmount, currency: currency).money
        return MoneyFormatter(locale: .current).accessibilityString(from: money)
    }
}
