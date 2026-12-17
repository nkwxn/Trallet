import SwiftUI
import UIKit
import XCTest
@testable import Trallet

final class DesignSystemTests: XCTestCase {
    private let appBundle = Bundle(for: AppDelegate.self)

    private let semanticTokens = [
        "AccentColor", "BackgroundColor", "CardBackgroundColor",
        "PrimaryText", "SecondaryText", "BorderSubtle",
        "ActionFill", "OnActionFill", "SuccessText", "ExpenseText", "WarningText"
    ]

    func testSemanticColorsResolveInAssetCatalog() {
        for token in semanticTokens {
            let color = UIColor(named: token, in: appBundle, compatibleWith: nil)
            XCTAssertNotNil(color, "Missing semantic color asset: \(token)")
        }
    }

    func testRepairedCardBackgroundKeepsTranslucency() throws {
        // The simulator's current appearance selects one of the documented
        // variants; either way the asset must remain translucent (50%/25%),
        // never an opaque hardcoded fallback.
        let color = try XCTUnwrap(UIColor(named: "CardBackgroundColor", in: appBundle, compatibleWith: nil))
        let alpha = Double(color.cgColor.alpha)
        XCTAssertNotEqual(alpha, 1.0)
        XCTAssertTrue(abs(alpha - 0.5) < 0.01 || abs(alpha - 0.25) < 0.01)
    }

    func testUnknownColorUsesSemanticFallback() {
        XCTAssertEqual(AppColors.ui("TralletMissingColor", fallback: .red), .red)
        XCTAssertEqual(AppColors.ui("AccentColor", fallback: .red), UIColor(named: "AccentColor", in: appBundle, compatibleWith: nil))
    }

    func testMoneyAdapterFormatsAtCurrencyScale() {
        let usd = CurrencyMetadata(code: "USD")!
        let text = AppMoneyAdapter.format(legacyAmount: 1234.5, currency: usd)
        XCTAssertTrue(text.hasPrefix("USD "))
        XCTAssertTrue(text.contains("234"))
        XCTAssertFalse(AppMoneyAdapter.accessibilityString(legacyAmount: 1234.5, currency: usd).isEmpty)
    }

    func testLayoutTokensMatchDesignContract() {
        XCTAssertEqual(AppSpacing.pageInset, 16)
        XCTAssertEqual(AppSpacing.cardPadding, 16)
        XCTAssertEqual(AppSpacing.relatedRow, 8)
        XCTAssertEqual(AppSpacing.sectionGap, 24)
        XCTAssertEqual(AppRadius.input, 12)
        XCTAssertEqual(AppRadius.card, 16)
        XCTAssertEqual(AppMetrics.minimumTouchTarget, 44)
    }

    @MainActor
    func testOnlyLastTransactionHistoryFooterMatchesAddButtonAndFootersCollapseWhenArchived() throws {
        let container = TestStoreFactory.inMemoryContainer()
        let helper = CoreDataHelper(context: container.viewContext)
        let wallet = SyntheticData.wallet(helper: helper)
        SyntheticData.transaction(helper: helper, wallet: wallet, date: SyntheticData.baseDate)
        SyntheticData.transaction(helper: helper, wallet: wallet, date: SyntheticData.baseDate.addingTimeInterval(86_400))
        let controller = WalletDetailController(style: .grouped)
        controller.cdHelper = helper
        controller.cdWallet = wallet
        controller.loadViewIfNeeded()
        let table = try XCTUnwrap(controller.tableView)
        let lastSection = table.numberOfSections - 1
        XCTAssertGreaterThan(lastSection, 1)

        // Earlier date groups use the compact footer; only the final group
        // reserves space for the floating Add Transaction button.
        XCTAssertEqual(controller.tableView(table, heightForFooterInSection: 0), .leastNonzeroMagnitude)
        XCTAssertEqual(controller.tableView(table, heightForFooterInSection: 1), 18)
        XCTAssertNotNil(controller.tableView(table, viewForFooterInSection: 1))
        XCTAssertEqual(
            controller.tableView(table, heightForFooterInSection: lastSection),
            FloatingAddButton.diameter
        )
        XCTAssertNotNil(controller.tableView(table, viewForFooterInSection: lastSection))

        // Archived wallets are read-only and hide transaction footers entirely.
        XCTAssertTrue(helper.setArchived(wallet, archived: true))
        controller.reloadTable()
        XCTAssertEqual(controller.tableView(table, heightForFooterInSection: 1), .leastNonzeroMagnitude)
        XCTAssertNil(controller.tableView(table, viewForFooterInSection: 1))
        XCTAssertEqual(controller.tableView(table, heightForFooterInSection: lastSection), .leastNonzeroMagnitude)
        XCTAssertNil(controller.tableView(table, viewForFooterInSection: lastSection))

        XCTAssertTrue(helper.setArchived(wallet, archived: false))
        controller.reloadTable()
        XCTAssertEqual(controller.tableView(table, heightForFooterInSection: 1), 18)
        XCTAssertEqual(
            controller.tableView(table, heightForFooterInSection: lastSection),
            FloatingAddButton.diameter
        )
    }
}
