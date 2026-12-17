import XCTest
@testable import Trallet

enum TestCSVParser {
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let characters = Array(text)
        var index = 0

        while index < characters.count {
            let character = characters[index]
            if inQuotes {
                if character == "\"" {
                    let next = index + 1
                    if next < characters.count, characters[next] == "\"" {
                        field.append("\"")
                        index = next + 1
                        continue
                    }
                    inQuotes = false
                    index += 1
                    continue
                }
                field.append(character)
                index += 1
                continue
            }

            if character == "\"" {
                inQuotes = true
                index += 1
            } else if character == "," {
                row.append(field)
                field = ""
                index += 1
            } else if character.isNewline {
                row.append(field)
                field = ""
                rows.append(row)
                row = []
                index += 1
            } else {
                field.append(character)
                index += 1
            }
        }

        if !row.isEmpty || !field.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}

final class CSVExporterTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let eur = CurrencyMetadata(code: "EUR")!
    private let jpy = CurrencyMetadata(code: "JPY")!
    private let captured = Date(timeIntervalSince1970: 1_700_000_000)

    private func money(_ major: String, _ currency: CurrencyMetadata? = nil) -> Money {
        try! Money(
            exactMajor: Decimal(string: major, locale: Locale(identifier: "en_US_POSIX"))!,
            currency: currency ?? usd
        )
    }

    private func wallet(name: String = "Synthetic Trip", currency: CurrencyMetadata? = nil) -> WalletSnapshot {
        let currency = currency ?? usd
        let summary = WalletFinancialSummary(
            cashAvailable: .zero(currency),
            cashExpenseTotal: .zero(currency),
            cardSpend: .zero(currency),
            totalTripSpend: .zero(currency),
            incomeTotal: .zero(currency),
            budgetRemaining: nil,
            overBudget: false,
            cardLimitRemaining: nil,
            cardLimitIsReferenceOnly: false
        )
        return WalletSnapshot(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: name,
            currency: currency,
            creationDate: captured,
            updatedAt: captured,
            archivedAt: nil,
            budget: nil,
            homeCurrency: nil,
            defaultRate: nil,
            cardLimit: nil,
            cardLimitCurrency: nil,
            summary: summary
        )
    }

    private func entry(
        _ kind: TransactionKind,
        _ major: String,
        currency: CurrencyMetadata? = nil,
        category: String? = nil,
        date: Date? = Date(timeIntervalSince1970: 1_700_000_000),
        createdAt: Date? = Date(timeIntervalSince1970: 1_700_000_000),
        notes: String? = nil,
        rateSnapshot: ExchangeRateSnapshot? = nil,
        id: UUID = UUID()
    ) -> LedgerEntry {
        let category = category ?? (kind == .openingBalance ? "Opening Balance" : (kind == .topUp ? "Top up" : "Food"))
        return LedgerEntry(
            id: id,
            kind: kind,
            amount: money(major, currency),
            category: category,
            date: date,
            createdAt: createdAt,
            updatedAt: nil,
            paymentMethod: PaymentMethod.forKind(kind),
            notes: notes,
            rateSnapshot: rateSnapshot,
            location: LocationInfo(name: "Synthetic Place", latitude: -37.8136, longitude: 144.9631),
            attachmentIDs: [UUID()],
            hasAnomaly: false
        )
    }

    private func rate(home: CurrencyMetadata, rate: String, capturedAt: Date? = nil) -> ExchangeRateSnapshot {
        try! ExchangeRateSnapshot(
            homeCurrency: home,
            rate: Decimal(string: rate, locale: Locale(identifier: "en_US_POSIX"))!,
            source: .manual,
            capturedAt: capturedAt
        )
    }

    private func parsedRows(wallet: WalletSnapshot, entries: [LedgerEntry]) throws -> [[String]] {
        let text = try WalletCSVExporter.string(wallet: wallet, entries: entries)
        return TestCSVParser.parse(text)
    }

    private func dictionary(_ row: [String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: zip(WalletCSVExporter.columns, row))
    }

    // MARK: - Contract

    func testHeaderOrderUTF8AndCRLF() throws {
        let text = try WalletCSVExporter.string(wallet: wallet(), entries: [entry(.cashExpense, "1")])
        let data = Data(text.utf8)

        XCTAssertTrue(text.hasPrefix(WalletCSVExporter.columns.joined(separator: ",") + "\r\n"))
        XCTAssertTrue(text.hasSuffix("\r\n"))
        XCTAssertFalse(text.hasSuffix("\r\n\r\n"))
        XCTAssertNotEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
        XCTAssertEqual(String(data: data, encoding: .utf8), text)
        XCTAssertEqual(TestCSVParser.parse(text).first, WalletCSVExporter.columns)
        XCTAssertEqual(WalletCSVExporter.columns.count, 15)
    }

    func testCompleteHistoryIncludesFundingAndSortsDeterministically() throws {
        let wallet = wallet()
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = day1.addingTimeInterval(86_400)
        let entries = [
            entry(.cashExpense, "5", category: "Undated", date: nil, createdAt: day2, id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!),
            entry(.cardExpense, "50", category: "Transport", date: day2, id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!),
            entry(.openingBalance, "500", date: day1, id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!),
            entry(.topUp, "100", date: day1, id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!),
            entry(.cashExpense, "75", category: "Food", date: day1, id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!)
        ]

        let rows = try parsedRows(wallet: wallet, entries: entries)
        XCTAssertEqual(rows.count, 6)
        let dataRows = Array(rows.dropFirst()).map(dictionary)

        XCTAssertEqual(dataRows.map { $0["Transaction Type"] }, [
            "openingBalance", "topUp", "cashExpense", "cardExpense", "cashExpense"
        ])
        XCTAssertEqual(dataRows.map { $0["Payment Method"] }, ["", "", "cash", "card", "cash"])
        XCTAssertEqual(dataRows.compactMap { $0["Notes"] }, ["", "", "", "", ""])
        XCTAssertEqual(dataRows[2]["Category"], "Food")
        XCTAssertEqual(dataRows[4]["Category"], "Undated")
        XCTAssertEqual(dataRows[4]["Transaction Date"], "")
        XCTAssertTrue(dataRows.allSatisfy { $0["Wallet ID"] == wallet.id.uuidString })
        XCTAssertTrue(dataRows.allSatisfy { $0["Wallet Name"] == wallet.name })
        XCTAssertTrue(dataRows.allSatisfy { $0["Accounting Currency"] == "USD" })
    }

    func testMissingMetadataProducesBlankFields() throws {
        let entry = entry(.cashExpense, "12", date: nil, notes: nil)
        let rows = try parsedRows(wallet: wallet(), entries: [entry])
        let row = dictionary(try XCTUnwrap(rows.dropFirst().first))

        XCTAssertEqual(row["Transaction ID"], entry.id.uuidString)
        XCTAssertEqual(row["Transaction Date"], "")
        XCTAssertEqual(row["Home Currency"], "")
        XCTAssertEqual(row["Exchange Rate"], "")
        XCTAssertEqual(row["Exchange Rate Source"], "")
        XCTAssertEqual(row["Exchange Rate Timestamp"], "")
        XCTAssertEqual(row["Home Currency Amount"], "")
        XCTAssertEqual(row["Notes"], "")
    }

    func testRateSnapshotFieldsAndISO8601Timestamp() throws {
        let snapshot = rate(home: eur, rate: "0.9123456789", capturedAt: captured)
        let expenseDate = Date(timeIntervalSince1970: 1_700_000_000)
        let entry = entry(.cashExpense, "10", date: expenseDate, rateSnapshot: snapshot)
        let rows = try parsedRows(wallet: wallet(), entries: [entry])
        let row = dictionary(try XCTUnwrap(rows.dropFirst().first))

        XCTAssertEqual(row["Transaction Date"], "2023-11-14T22:13:20.000Z")
        XCTAssertEqual(row["Home Currency"], "EUR")
        XCTAssertEqual(row["Exchange Rate"], "0.9123456789")
        XCTAssertEqual(row["Exchange Rate Source"], "manual")
        XCTAssertEqual(row["Exchange Rate Timestamp"], "2023-11-14T22:13:20.000Z")
        XCTAssertEqual(row["Home Currency Amount"], "9.12")
    }

    func testFundingSnapshotIsExported() throws {
        let snapshot = rate(home: eur, rate: "0.9")
        let entries = [entry(.openingBalance, "500", rateSnapshot: snapshot)]
        let rows = try parsedRows(wallet: wallet(), entries: entries)
        let row = dictionary(try XCTUnwrap(rows.dropFirst().first))

        XCTAssertEqual(row["Transaction Type"], "openingBalance")
        XCTAssertEqual(row["Home Currency"], "EUR")
        XCTAssertEqual(row["Home Currency Amount"], "450.00")
    }

    // MARK: - Formatting

    func testCurrencyPrecisionAndLocaleIndependentFormatting() {
        XCTAssertEqual(WalletCSVExporter.formatMoney(money("75.5", usd)), "75.50")
        XCTAssertEqual(WalletCSVExporter.formatMoney(money("123.45", CurrencyMetadata(code: "SGD")!)), "123.45")
        XCTAssertEqual(WalletCSVExporter.formatMoney(money("2000000", CurrencyMetadata(code: "IDR")!)), "2000000.00")
        XCTAssertEqual(WalletCSVExporter.formatMoney(money("1000", jpy)), "1000")
        XCTAssertEqual(WalletCSVExporter.formatMoney(money("1.234", CurrencyMetadata(code: "KWD")!)), "1.234")
        XCTAssertEqual(WalletCSVExporter.formatMoney(Money(minorUnits: -1_234, currency: usd)), "-12.34")
        XCTAssertEqual(WalletCSVExporter.formatMoney(Money(minorUnits: -1, currency: usd)), "-0.01")
        XCTAssertEqual(WalletCSVExporter.formatMoney(Money(minorUnits: -1, currency: jpy)), "-1")
        XCTAssertEqual(WalletCSVExporter.formatRate(Decimal(string: "0.00000001", locale: Locale(identifier: "en_US_POSIX"))!), "0.00000001")
        XCTAssertEqual(WalletCSVExporter.formatRate(Decimal(string: "16000.50", locale: Locale(identifier: "en_US_POSIX"))!), "16000.5")
    }

    // MARK: - Quoting and round-trip

    func testCommasQuotesMultilineUnicodeAndWhitespaceRoundTrip() throws {
        let testedWallet = wallet(name: "Trip, \"Ω\" 交通")
        let expense = entry(
            .cashExpense,
            "10",
            category: "Food, \"Café\"",
            notes: "Line 1\nLine 2, with \"quotes\" and 日本語\nEnd",
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!
        )
        let rows = try parsedRows(wallet: testedWallet, entries: [expense])
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[1].count, WalletCSVExporter.columns.count)
        let row = dictionary(rows[1])
        XCTAssertEqual(row["Wallet Name"], "Trip, \"Ω\" 交通")
        XCTAssertEqual(row["Category"], "Food, \"Café\"")
        XCTAssertEqual(row["Notes"], "Line 1\nLine 2, with \"quotes\" and 日本語\nEnd")

        let trailing = entry(.cashExpense, "1", notes: " padded ")
        let trailingRows = try parsedRows(wallet: wallet(), entries: [trailing])
        XCTAssertEqual(dictionary(trailingRows[1])["Notes"], " padded ")

        let crlf = entry(.cashExpense, "1", notes: "Line 1\r\nLine 2")
        let crlfText = try WalletCSVExporter.string(wallet: wallet(), entries: [crlf])
        XCTAssertTrue(crlfText.contains("\"Line 1\r\nLine 2\""))
        let crlfRows = TestCSVParser.parse(crlfText)
        XCTAssertEqual(crlfRows.count, 2)
        XCTAssertEqual(dictionary(crlfRows[1])["Notes"], "Line 1\r\nLine 2")
    }

    func testEmbeddedQuotesAreDoubled() throws {
        let entry = entry(.cashExpense, "1", notes: "say \"hello\"")
        let text = try WalletCSVExporter.string(wallet: wallet(), entries: [entry])
        XCTAssertTrue(text.contains("\"say \"\"hello\"\"\""))
    }

    // MARK: - Formula injection prevention

    func testDangerousPrefixesAreNeutralizedIncludingAfterLeadingWhitespace() {
        let dangerous = [
            "=SUM(A1)",
            "+1+1",
            "-2",
            "@cmd",
            "\t=1",
            "\r=1",
            "\n=1",
            "  =1",
            " \t+1",
            "\n@x",
            "  -2",
            "\r\n=1",
            "\tSafe",
            "\rSafe",
            "\nSafe",
            "\r\nSafe"
        ]
        for value in dangerous {
            XCTAssertEqual(
                WalletCSVExporter.neutralizeFormula(value),
                "'" + value,
                "Expected formula prefix neutralization for \(value.debugDescription)"
            )
        }
    }

    func testSafeTextAndInternalFormulaCharactersAreUnchanged() {
        let safe = ["", " ", "value", "Hello = world", "a + b", "x@y", "  value", "line1\n=notprefix"]
        for value in safe {
            XCTAssertEqual(WalletCSVExporter.neutralizeFormula(value), value)
        }
    }

    func testExportSanitizesOnlyUserTextAndLeavesNumericAmountsUntouched() throws {
        let expense = entry(
            .cashExpense,
            "12.34",
            category: "=SUM(1,2)",
            notes: "  @cmd",
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!
        )
        let rows = try parsedRows(wallet: wallet(name: "=Evil"), entries: [expense])
        let row = dictionary(rows[1])

        XCTAssertEqual(row["Wallet Name"], "'=Evil")
        XCTAssertEqual(row["Category"], "'=SUM(1,2)")
        XCTAssertEqual(row["Notes"], "'  @cmd")
        XCTAssertEqual(row["Transaction Amount"], "12.34")
        XCTAssertFalse(row["Transaction Amount"]?.hasPrefix("'") ?? true)

        let negative = entry(.cashExpense, "-5", id: UUID())
        let negativeRows = try parsedRows(wallet: wallet(), entries: [negative])
        let negativeRow = dictionary(negativeRows[1])
        XCTAssertEqual(negativeRow["Transaction Amount"], "-5.00")
        XCTAssertFalse(negativeRow["Transaction Amount"]?.hasPrefix("'") ?? true)
    }

    // MARK: - Invalid conversion metadata

    func testInvalidStoredSameCurrencyRateThrows() {
        let invalid = rate(home: usd, rate: "2")
        let entries = [entry(.cashExpense, "10", rateSnapshot: invalid)]
        XCTAssertThrowsError(try WalletCSVExporter.data(wallet: wallet(), entries: entries)) { error in
            XCTAssertEqual(error as? ExportError, .invalidStoredRate)
        }
    }

    func testConversionOverflowThrows() {
        let huge = rate(home: jpy, rate: "100000000000000000000")
        let entries = [entry(.cashExpense, "100", rateSnapshot: huge)]
        XCTAssertThrowsError(try WalletCSVExporter.data(wallet: wallet(), entries: entries)) { error in
            XCTAssertEqual(error as? ExportError, .conversionOverflow)
        }
    }

    func testExcludedLocationAndAttachmentDataNeverAppearInCSV() throws {
        let wallet = wallet(name: "Private Trip")
        let entry = entry(.cashExpense, "10", notes: "Visible note")
        let text = try WalletCSVExporter.string(wallet: wallet, entries: [entry])
        XCTAssertFalse(text.contains("Synthetic Place"))
        XCTAssertFalse(text.contains("-37.8136"))
        XCTAssertFalse(text.contains("144.9631"))
        XCTAssertFalse(text.contains(entry.attachmentIDs[0].uuidString))
    }

    func testEmptyHistoryProducesHeaderOnly() throws {
        let rows = try parsedRows(wallet: wallet(), entries: [])
        XCTAssertEqual(rows, [WalletCSVExporter.columns])
    }
}
