//
//  Money.swift
//  Trallet
//
//  Exact monetary value: Int64 minor units + ISO 4217 currency metadata.
//  Foundation-only and independent of UIKit, SwiftUI and Core Data.
//

import Foundation

enum MoneyError: Error, Equatable {
    case unsupportedCurrency(String)
    case invalidInput
    case negativeAmountNotAllowed
    case fractionalDigitsExceeded(maximum: Int)
    case currencyMismatch(expected: String, actual: String)
    case overflow
    case invalidRate
}

/// An exact amount of money in a supported currency.
///
/// Amounts are stored as integer minor units so no binary floating point value
/// ever participates in financial arithmetic. Signed values are permitted for
/// derived balances; call sites that forbid negatives validate before storing.
struct Money: Hashable {
    let minorUnits: Int64
    let currency: CurrencyMetadata

    init(minorUnits: Int64, currency: CurrencyMetadata) {
        self.minorUnits = minorUnits
        self.currency = currency
    }

    // MARK: - Construction

    /// Creates money for a **calculated** value, rounding exactly once at the
    /// currency scale with the documented banker's rounding policy.
    init(calculated amount: Decimal, currency: CurrencyMetadata) throws {
        let rounded = Self.rounded(amount, scale: currency.scale)
        guard let minor = Self.int64Exact(rounded * Self.powerOfTen(currency.scale)) else {
            throw MoneyError.overflow
        }
        self.init(minorUnits: minor, currency: currency)
    }

    /// Creates money from user-supplied major units **without rounding**:
    /// values with more fractional digits than the currency scale are rejected.
    init(exactMajor amount: Decimal, currency: CurrencyMetadata) throws {
        guard !amount.isNaN else { throw MoneyError.invalidInput }
        let scaled = amount * Self.powerOfTen(currency.scale)
        guard scaled == Self.rounded(scaled, scale: 0) else {
            throw MoneyError.fractionalDigitsExceeded(maximum: Int(currency.scale))
        }
        guard let minor = Self.int64Exact(scaled) else { throw MoneyError.overflow }
        self.init(minorUnits: minor, currency: currency)
    }

    static func zero(_ currency: CurrencyMetadata) -> Money {
        Money(minorUnits: 0, currency: currency)
    }

    // MARK: - Locale-aware parsing

    /// Parses user input honoring the locale's decimal and grouping separators.
    /// The decimal separator is resolved by position when both separators occur.
    static func parse(
        _ text: String,
        currency: CurrencyMetadata,
        locale: Locale = .current,
        allowsNegative: Bool = true
    ) throws -> Money {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { throw MoneyError.invalidInput }
        body = body.replacingOccurrences(of: "\u{00A0}", with: "")
        body = body.replacingOccurrences(of: " ", with: "")

        var isNegative = false
        if body.hasPrefix("-") {
            isNegative = true
            body.removeFirst()
        } else if body.hasPrefix("+") {
            body.removeFirst()
        }
        guard !body.isEmpty else { throw MoneyError.invalidInput }

        // Only digits and the two conventional separators may appear.
        guard body.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," }) else {
            throw MoneyError.invalidInput
        }

        let decimalSeparator = locale.decimalSeparator ?? "."
        let groupingSeparator = locale.groupingSeparator ?? ","

        let dots = body.filter { $0 == "." }.count
        let commas = body.filter { $0 == "," }.count

        var decimalChar: Character?
        var groupingChar: Character?

        if dots > 0 && commas > 0 {
            // The rightmost separator is the decimal point.
            let lastDot = body.lastIndex(of: ".")
            let lastComma = body.lastIndex(of: ",")
            if let dot = lastDot, let comma = lastComma, dot > comma {
                decimalChar = "."
                groupingChar = ","
            } else {
                decimalChar = ","
                groupingChar = "."
            }
        } else if dots + commas > 0 {
            let candidate: Character = dots > 0 ? "." : ","
            let occurrences = dots + commas
            let localeDecimal = decimalSeparator.first
            let localeGrouping = groupingSeparator.first

            if candidate == localeDecimal {
                guard occurrences == 1 else { throw MoneyError.invalidInput }
                decimalChar = candidate
            } else if candidate == localeGrouping {
                // A single occurrence shaped like a fraction is accepted as a
                // typed decimal even when it is the locale grouping separator.
                if occurrences == 1, currency.scale > 0, let index = body.firstIndex(of: candidate) {
                    let suffix = body[body.index(after: index)...]
                    if suffix.count == Int(currency.scale), suffix.allSatisfy({ $0.isNumber }) {
                        decimalChar = candidate
                    }
                }
            } else {
                // Non-Latin separator preference: treat by shape.
                if occurrences == 1, currency.scale > 0, let index = body.firstIndex(of: candidate) {
                    let suffix = body[body.index(after: index)...]
                    if suffix.count == Int(currency.scale), suffix.allSatisfy({ $0.isNumber }) {
                        decimalChar = candidate
                    }
                }
            }
            if decimalChar == nil {
                groupingChar = candidate
            }
        }

        var integerPart = body
        var fractionPart = ""

        if let decimalChar = decimalChar, let index = body.firstIndex(of: decimalChar) {
            integerPart = String(body[..<index])
            fractionPart = String(body[body.index(after: index)...])
            if fractionPart.contains(decimalChar) { throw MoneyError.invalidInput }
        }
        if let groupingChar = groupingChar {
            integerPart = integerPart.replacingOccurrences(of: String(groupingChar), with: "")
        }

        guard integerPart.allSatisfy({ $0.isNumber }), fractionPart.allSatisfy({ $0.isNumber }) else {
            throw MoneyError.invalidInput
        }
        guard fractionPart.count <= Int(currency.scale) else {
            throw MoneyError.fractionalDigitsExceeded(maximum: Int(currency.scale))
        }
        if isNegative && !allowsNegative { throw MoneyError.negativeAmountNotAllowed }

        let canonical = (integerPart.isEmpty ? "0" : integerPart)
            + (fractionPart.isEmpty ? "" : "." + fractionPart)
        guard let major = Decimal(string: canonical, locale: Locale(identifier: "en_US_POSIX")) else {
            throw MoneyError.invalidInput
        }
        let amount = try Money(exactMajor: isNegative ? -major : major, currency: currency)
        return amount
    }

    // MARK: - Arithmetic

    func adding(_ other: Money) throws -> Money {
        try requireSameCurrency(as: other)
        let (sum, overflow) = minorUnits.addingReportingOverflow(other.minorUnits)
        guard !overflow else { throw MoneyError.overflow }
        return Money(minorUnits: sum, currency: currency)
    }

    func subtracting(_ other: Money) throws -> Money {
        try requireSameCurrency(as: other)
        let (difference, overflow) = minorUnits.subtractingReportingOverflow(other.minorUnits)
        guard !overflow else { throw MoneyError.overflow }
        return Money(minorUnits: difference, currency: currency)
    }

    func negated() throws -> Money {
        let (value, overflow) = Int64.zero.subtractingReportingOverflow(minorUnits)
        guard !overflow else { throw MoneyError.overflow }
        return Money(minorUnits: value, currency: currency)
    }

    var isNegative: Bool { minorUnits < 0 }
    var isZero: Bool { minorUnits == 0 }

    var majorUnits: Decimal {
        Decimal(minorUnits) / Self.powerOfTen(currency.scale)
    }

    // MARK: - Conversion

    /// Converts to another currency using `homePerUnit` (home currency units per
    /// accounting-currency unit), rounding exactly once at the target scale.
    func converted(homePerUnit rate: Decimal, to target: CurrencyMetadata) throws -> Money {
        guard !rate.isNaN else { throw MoneyError.invalidRate }
        if target.code == currency.code {
            guard rate == 1 else { throw MoneyError.invalidRate }
            return self
        }
        guard rate > 0 else { throw MoneyError.invalidRate }
        let convertedMajor = majorUnits * rate
        return try Money(calculated: convertedMajor, currency: target)
    }

    private func requireSameCurrency(as other: Money) throws {
        guard other.currency.code == currency.code else {
            throw MoneyError.currencyMismatch(expected: currency.code, actual: other.currency.code)
        }
    }

    // MARK: - Legacy compatibility boundary

    /// Converts a legacy `Double` amount using the documented Decimal-from-text
    /// policy: the shortest round-trip representation is parsed as a decimal and
    /// then rounded once at the currency scale. Only migration and the legacy
    /// adapter may use this; new business logic never touches `Double`.
    static func legacy(_ value: Double, currency: CurrencyMetadata) -> (money: Money, precisionLoss: Bool) {
        let text = String(describing: value)
        let decimal = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(value)
        let rounded = rounded(decimal, scale: currency.scale)
        let minor = int64Exact(rounded * powerOfTen(currency.scale)) ?? 0
        let hadLoss = rounded != decimal || int64Exact(rounded * powerOfTen(currency.scale)) == nil
        return (Money(minorUnits: minor, currency: currency), hadLoss)
    }

    // MARK: - Decimal helpers

    static func rounded(_ value: Decimal, scale: Int16) -> Decimal {
        let handler = NSDecimalNumberHandler(
            roundingMode: .bankers,
            scale: scale,
            raiseOnExactness: false,
            raiseOnOverflow: false,
            raiseOnUnderflow: false,
            raiseOnDivideByZero: false
        )
        return NSDecimalNumber(decimal: value).rounding(accordingToBehavior: handler).decimalValue
    }

    static func powerOfTen(_ exponent: Int16) -> Decimal {
        var result = Decimal(1)
        guard exponent > 0 else { return result }
        for _ in 0..<exponent { result *= 10 }
        return result
    }

    static func int64Exact(_ value: Decimal) -> Int64? {
        guard !value.isNaN else { return nil }
        let number = NSDecimalNumber(decimal: value)
        guard number.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending,
              number.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending else {
            return nil
        }
        return number.int64Value
    }
}
