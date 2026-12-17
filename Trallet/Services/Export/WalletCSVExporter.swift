//
//  WalletCSVExporter.swift
//  Trallet
//
//  Pure CSV builder for one wallet. Includes the complete transaction history
//  (funding and expenses), excludes attachments/locations/coordinates, and
//  applies exact, locale-independent formatting plus CSV formula defense.
//

import Foundation

enum ExportError: Error, Equatable {
    case walletUnavailable
    case repositoryFailure
    case alreadyInProgress
    case invalidStoredRate
    case conversionOverflow
    case encodingFailed
    case fileCreationFailed
}

enum WalletCSVExporter {
    static let columns: [String] = [
        "Wallet ID",
        "Wallet Name",
        "Transaction ID",
        "Transaction Date",
        "Transaction Type",
        "Category",
        "Payment Method",
        "Transaction Amount",
        "Accounting Currency",
        "Home Currency",
        "Exchange Rate",
        "Exchange Rate Source",
        "Exchange Rate Timestamp",
        "Home Currency Amount",
        "Notes"
    ]

    private enum Cell {
        case userText(String)
        case invariant(String)
    }

    /// Generates UTF-8 CSV data with CRLF rows and no byte-order mark.
    static func data(wallet: WalletSnapshot, entries: [LedgerEntry]) throws -> Data {
        Data(try string(wallet: wallet, entries: entries).utf8)
    }

    static func string(wallet: WalletSnapshot, entries: [LedgerEntry]) throws -> String {
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var rows: [String] = [serialize(columns.map(Cell.invariant))]
        for entry in sorted(entries) {
            let cells = try row(for: entry, wallet: wallet, isoFormatter: isoFormatter)
            rows.append(serialize(cells))
        }
        return rows.joined(separator: "\r\n") + "\r\n"
    }

    // MARK: - Row contract

    private static func row(
        for entry: LedgerEntry,
        wallet: WalletSnapshot,
        isoFormatter: ISO8601DateFormatter
    ) throws -> [Cell] {
        let paymentMethod = PaymentMethod.forKind(entry.kind)?.rawValue ?? ""
        let transactionDate = entry.date.map { isoFormatter.string(from: $0) } ?? ""

        var homeCurrency = ""
        var exchangeRate = ""
        var exchangeRateSource = ""
        var exchangeRateTimestamp = ""
        var homeAmount = ""

        if let snapshot = entry.rateSnapshot {
            do {
                try snapshot.validate(forAccountingCurrency: wallet.currency)
            } catch {
                throw ExportError.invalidStoredRate
            }
            let converted: Money
            do {
                converted = try snapshot.homeAmount(for: entry.amount)
            } catch MoneyError.overflow {
                throw ExportError.conversionOverflow
            } catch {
                throw ExportError.invalidStoredRate
            }
            homeCurrency = snapshot.homeCurrency.code
            exchangeRate = formatRate(snapshot.rate)
            exchangeRateSource = snapshot.source.rawValue
            exchangeRateTimestamp = snapshot.capturedAt.map { isoFormatter.string(from: $0) } ?? ""
            homeAmount = formatMoney(converted)
        }

        return [
            .invariant(wallet.id.uuidString),
            .userText(wallet.name),
            .invariant(entry.id.uuidString),
            .invariant(transactionDate),
            .invariant(entry.kind.rawValue),
            .userText(entry.category),
            .invariant(paymentMethod),
            .invariant(formatMoney(entry.amount)),
            .invariant(wallet.currency.code),
            .invariant(homeCurrency),
            .invariant(exchangeRate),
            .invariant(exchangeRateSource),
            .invariant(exchangeRateTimestamp),
            .invariant(homeAmount),
            .userText(entry.notes ?? "")
        ]
    }

    // MARK: - Deterministic ordering

    static func sorted(_ entries: [LedgerEntry]) -> [LedgerEntry] {
        entries.sorted { lhs, rhs in
            switch (lhs.date, rhs.date) {
            case let (left?, right?):
                if left != right { return left < right }
            case (.some, nil):
                return true
            case (nil, .some):
                return false
            case (nil, nil):
                break
            }

            switch (lhs.createdAt, rhs.createdAt) {
            case let (left?, right?):
                if left != right { return left < right }
            case (.some, nil):
                return true
            case (nil, .some):
                return false
            case (nil, nil):
                break
            }

            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    // MARK: - CSV security and quoting

    /// Neutralizes spreadsheet formula prefixes in user-controlled text.
    /// Checks the first non-whitespace character and treats leading tab/CR/LF
    /// as dangerous even when they are whitespace.
    static func neutralizeFormula(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let characters = Array(text)
        var index = 0
        var dangerousControl = false
        while index < characters.count, characters[index].isWhitespace {
            let character = characters[index]
            if character == "\t" || character.isNewline {
                dangerousControl = true
            }
            index += 1
        }
        let startsWithFormula = index < characters.count && "=+-@".contains(characters[index])
        return (dangerousControl || startsWithFormula) ? "'" + text : text
    }

    static func escape(_ value: String) -> String {
        let needsQuoting = value.contains { character in
            character == "," || character == "\"" || character.isNewline || character == "\t"
        } || value.first?.isWhitespace == true || value.last?.isWhitespace == true
        guard needsQuoting else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func serialize(_ cells: [Cell]) -> String {
        cells.map { cell in
            switch cell {
            case .userText(let text):
                return escape(neutralizeFormula(text))
            case .invariant(let value):
                return escape(value)
            }
        }.joined(separator: ",")
    }

    // MARK: - Invariant numeric and date formatting

    /// Formats exact minor units at the currency's fixed scale with a dot
    /// decimal separator, no grouping separators, and no binary floating point.
    static func formatMoney(_ money: Money) -> String {
        let minor = money.minorUnits
        let negative = minor < 0
        let magnitude = minor.magnitude
        let scale = Int(money.currency.scale)
        let sign = negative ? "-" : ""
        guard scale > 0 else { return sign + String(magnitude) }

        var divisor: UInt64 = 1
        for _ in 0..<scale { divisor *= 10 }
        let whole = magnitude / divisor
        let remainder = magnitude % divisor
        let fraction = String(remainder)
        let padded = String(repeating: "0", count: max(0, scale - fraction.count)) + fraction
        return "\(sign)\(whole).\(padded)"
    }

    /// Preserves the stored Decimal value in invariant dot-decimal notation.
    static func formatRate(_ rate: Decimal) -> String {
        let posix = Locale(identifier: "en_US_POSIX")
        return NSDecimalNumber(decimal: rate).description(withLocale: posix)
    }
}
