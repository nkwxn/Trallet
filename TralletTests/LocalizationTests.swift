import XCTest
@testable import Trallet

final class LocalizationTests: XCTestCase {
    private let bundle = Bundle(for: AppDelegate.self)

    private func money(_ minorUnits: Int64, _ code: String) throws -> Money {
        Money(minorUnits: minorUnits, currency: try XCTUnwrap(CurrencyMetadata(code: code)))
    }

    func testEnglishStringCatalogIsBundledWithBaselineEntries() throws {
        let url = try XCTUnwrap(bundle.url(forResource: "Localizable", withExtension: "strings"))
        let compiled = try XCTUnwrap(NSDictionary(contentsOf: url))
        for key in [
            "Profile",
            "Privacy",
            "Reset all Trallet data?",
            "Unable to save transaction",
            "Delete Wallet?",
            "Search category or notes",
            "%@ (Archived)",
            "Trip budget, %@. Spent %@. %@ used. %@ over budget.",
            "Welcome back, %@",
            "Active",
            "No archived wallets",
            "Choose on Map",
            "Enter Location",
            "Attachment Limit",
            "You can add up to %ld receipts per transaction.",
            "No transactions match your search"
        ] {
            XCTAssertEqual(compiled[key] as? String, key, "Missing English catalog key: \(key)")
        }
    }

    func testInfoPlistStringsAreLocalizedEnglishBaseline() throws {
        let localizedInfoURL = try XCTUnwrap(
            bundle.url(forResource: "InfoPlist", withExtension: "strings", subdirectory: "en.lproj")
        )
        let localizedInfo = try XCTUnwrap(NSDictionary(contentsOf: localizedInfoURL))
        XCTAssertNotNil(localizedInfo["NSCameraUsageDescription"] as? String)
        XCTAssertNotNil(localizedInfo["NSLocationWhenInUseUsageDescription"] as? String)
        XCTAssertNil(localizedInfo["NSPhotoLibraryUsageDescription"])
    }

    func testStoryboardLocalizedStringsAreBundledForEnglish() throws {
        let mainStringsURL = try XCTUnwrap(
            bundle.url(forResource: "Main", withExtension: "strings", subdirectory: "en.lproj")
        )
        let mainStrings = try XCTUnwrap(NSDictionary(contentsOf: mainStringsURL))
        let values = mainStrings.allValues.compactMap { $0 as? String }
        XCTAssertTrue(values.contains("New Transaction"))
        XCTAssertTrue(values.contains("Transaction History"))
        XCTAssertTrue(values.contains("Categories"))
    }

    func testUIKitSourcesContainNoUnlocalizedUserFacingLiterals() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Trallet")
        let allowedFiles: Set<String> = [
            "SplashViewController.swift", // brand wordmark "Trallet"
            "WalletCSVExporter.swift",    // invariant CSV column contract
            "ExportFileStore.swift",      // internal file naming
            "AppColors.swift"             // asset names
        ]
        let pattern = try NSRegularExpression(
            pattern: #"(?:title|message|placeholder|accessibilityLabel|accessibilityHint|textLabel\?\.text|detailTextLabel\?\.text|\.text)\s*[:=]\s*"[A-Z]"#
        )
        let fileManager = FileManager.default
        let enumerator = try XCTUnwrap(fileManager.enumerator(at: root, includingPropertiesForKeys: nil))
        var offenders: [String] = []
        while let url = enumerator.nextObject() as? URL {
            guard url.pathExtension == "swift", !allowedFiles.contains(url.lastPathComponent) else { continue }
            // SwiftUI views localize literals automatically through
            // LocalizedStringKey and the String Catalog; this guard covers
            // UIKit/Foundation code that needs explicit NSLocalizedString.
            if url.path.contains("/Features/") { continue }
            guard let source = try? String(contentsOf: url, encoding: .utf8) else { continue }
            for (index, line) in source.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                if line.contains("NSLocalizedString") || line.contains("String(localized") { continue }
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") || trimmed.hasPrefix("*") || trimmed.hasPrefix("/*") { continue }
                let range = NSRange(line.startIndex..., in: line)
                if pattern.firstMatch(in: String(line), range: range) != nil {
                    offenders.append("\(url.lastPathComponent):\(index + 1): \(trimmed)")
                }
            }
        }
        XCTAssertTrue(
            offenders.isEmpty,
            "User-facing string literals must be localized:\n" + offenders.joined(separator: "\n")
        )

        // Every NSLocalizedString key in the source must exist in the source
        // String Catalog (English identity values are omitted from the
        // compiled en string table by Xcode and fall back to the key).
        let catalogURL = root.appendingPathComponent("Supporting Files/Localizable.xcstrings")
        let catalogData = try Data(contentsOf: catalogURL)
        let catalog = try XCTUnwrap(JSONSerialization.jsonObject(with: catalogData) as? [String: Any])
        let catalogKeys = try XCTUnwrap(catalog["strings"] as? [String: Any])
        let keyPattern = try NSRegularExpression(pattern: #"NSLocalizedString\(\s*"((?:[^"\\]|\\.)*)""#)
        var missingKeys: [String] = []
        let enumerator2 = try XCTUnwrap(fileManager.enumerator(at: root, includingPropertiesForKeys: nil))
        while let url = enumerator2.nextObject() as? URL {
            guard url.pathExtension == "swift", let source = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let range = NSRange(source.startIndex..., in: source)
            for match in keyPattern.matches(in: source, range: range) {
                guard let keyRange = Range(match.range(at: 1), in: source) else { continue }
                let key = String(source[keyRange]).replacingOccurrences(of: "\\\"", with: "\"")
                if catalogKeys[key] == nil { missingKeys.append(key) }
            }
        }
        XCTAssertTrue(
            missingKeys.isEmpty,
            "Missing catalog keys: " + Set(missingKeys).sorted().joined(separator: ", ")
        )
    }

    func testMoneyFormattingIsLocaleAwareAcrossRequiredLocales() throws {
        let usd = try money(123_456, "USD")
        let kwd = try money(1_234_567, "KWD")
        let jpy = try money(123_456, "JPY")

        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_US")).string(from: usd),
            "USD 1,234.56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_SG")).string(from: usd),
            "USD 1,234.56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "id_ID")).string(from: usd),
            "USD 1.234,56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "ja_JP")).string(from: usd),
            "USD 1,234.56"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_US")).string(from: kwd),
            "KWD 1,234.567"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "id_ID")).string(from: kwd),
            "KWD 1.234,567"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "ja_JP")).string(from: jpy),
            "JPY 123,456"
        )
    }

    func testParsingUsesLocaleSeparatorsWithoutChangingAccountingScale() throws {
        let usd = try XCTUnwrap(CurrencyMetadata(code: "USD"))
        let idr = try XCTUnwrap(CurrencyMetadata(code: "IDR"))
        let jpy = try XCTUnwrap(CurrencyMetadata(code: "JPY"))
        let kwd = try XCTUnwrap(CurrencyMetadata(code: "KWD"))

        XCTAssertEqual(
            try Money.parse("1.234,56", currency: usd, locale: Locale(identifier: "id_ID")).minorUnits,
            123_456
        )
        XCTAssertEqual(
            try Money.parse("1.234,56", currency: idr, locale: Locale(identifier: "id_ID")).minorUnits,
            123_456
        )
        XCTAssertEqual(
            try Money.parse("1,234", currency: jpy, locale: Locale(identifier: "ja_JP")).minorUnits,
            1_234
        )
        XCTAssertEqual(
            try Money.parse("1,234.567", currency: kwd, locale: Locale(identifier: "en_US")).minorUnits,
            1_234_567
        )
        XCTAssertThrowsError(
            try Money.parse("1,234.56", currency: jpy, locale: Locale(identifier: "en_US"))
        )
        XCTAssertThrowsError(
            try Money.parse("1.234,5678", currency: kwd, locale: Locale(identifier: "id_ID"))
        )
    }

    func testAccessibilityStringKeepsCurrencyCodeAndLocaleDigits() throws {
        let usd = try money(123_456, "USD")
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "en_US")).accessibilityString(from: usd),
            "1,234.56 USD"
        )
        XCTAssertEqual(
            MoneyFormatter(locale: Locale(identifier: "id_ID")).accessibilityString(from: usd),
            "1.234,56 USD"
        )
    }

    func testCurrencyMetadataNamesAreAvailableForSelectionLocales() throws {
        for code in ["USD", "SGD", "IDR", "JPY", "KWD"] {
            let metadata = try XCTUnwrap(CurrencyMetadata(code: code))
            XCTAssertFalse(metadata.displayName.isEmpty)
        }
    }
}
