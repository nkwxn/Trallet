import XCTest
@testable import Trallet

final class BudgetProgressTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!
    private let eur = CurrencyMetadata(code: "EUR")!
    private let enUS = Locale(identifier: "en_US")

    private func money(_ minor: Int64, _ currency: CurrencyMetadata? = nil) -> Money {
        Money(minorUnits: minor, currency: currency ?? usd)
    }

    private func summary(
        spend: Int64,
        remaining: Int64?,
        overBudget: Bool = false,
        currency: CurrencyMetadata? = nil
    ) -> WalletFinancialSummary {
        let currency = currency ?? usd
        return WalletFinancialSummary(
            cashAvailable: money(50_000, currency),
            cashExpenseTotal: money(spend, currency),
            cardSpend: money(0, currency),
            totalTripSpend: money(spend, currency),
            incomeTotal: money(0, currency),
            budgetRemaining: remaining.map { money($0, currency) },
            overBudget: overBudget,
            cardLimitRemaining: nil,
            cardLimitIsReferenceOnly: false
        )
    }

    func testNoBudgetCannotProduceProgress() {
        let progress = BudgetProgress(budget: money(40_000), summary: summary(spend: 12_500, remaining: nil))
        XCTAssertNil(progress)
    }

    func testZeroAndNegativeBudgetAreRejected() {
        XCTAssertNil(BudgetProgress(budget: money(0), summary: summary(spend: 0, remaining: 0)))
        XCTAssertNil(BudgetProgress(budget: money(-100), summary: summary(spend: 0, remaining: 100)))
    }

    func testCurrencyMismatchIsRejected() {
        let mismatched = BudgetProgress(budget: money(40_000, eur), summary: summary(spend: 12_500, remaining: 27_500))
        XCTAssertNil(mismatched)
    }

    func testZeroExpenses() throws {
        let progress = try XCTUnwrap(BudgetProgress(budget: money(40_000), summary: summary(spend: 0, remaining: 40_000)))
        XCTAssertEqual(progress.status, .onTrack)
        XCTAssertEqual(progress.percentUsed, 0)
        XCTAssertEqual(progress.visualProgress, 0)
        XCTAssertEqual(progress.budgetRemaining, money(40_000))
        XCTAssertNil(progress.overBudgetAmount)
        XCTAssertEqual(progress.percentText(locale: enUS), "0%")
        XCTAssertEqual(progress.spokenPercentText(locale: enUS), "0%")
    }

    func testWithinBudgetWorkedExample() throws {
        let progress = try XCTUnwrap(BudgetProgress(budget: money(40_000), summary: summary(spend: 12_500, remaining: 27_500)))
        XCTAssertEqual(progress.status, .onTrack)
        XCTAssertEqual(progress.totalTripSpend, money(12_500))
        XCTAssertEqual(progress.budgetRemaining, money(27_500))
        XCTAssertEqual(progress.percentUsed, Decimal(string: "31.25"))
        XCTAssertEqual(progress.visualProgress, 0.3125, accuracy: 0.0001)
        XCTAssertNil(progress.overBudgetAmount)
        XCTAssertEqual(progress.percentText(locale: enUS), "31.25%")
        XCTAssertEqual(progress.spokenPercentText(locale: enUS), "31%")
    }

    func testTrailingZerosAreTrimmedInPercentageText() throws {
        let thirtyTwoFive = try XCTUnwrap(BudgetProgress(budget: money(40_000), summary: summary(spend: 13_000, remaining: 27_000)))
        XCTAssertEqual(thirtyTwoFive.percentUsed, Decimal(string: "32.5"))
        XCTAssertEqual(thirtyTwoFive.percentText(locale: enUS), "32.5%")

        let twenty = try XCTUnwrap(BudgetProgress(budget: money(40_000), summary: summary(spend: 8_000, remaining: 32_000)))
        XCTAssertEqual(twenty.percentText(locale: enUS), "20%")
    }

    func testFullyConsumed() throws {
        let progress = try XCTUnwrap(BudgetProgress(budget: money(40_000), summary: summary(spend: 40_000, remaining: 0)))
        XCTAssertEqual(progress.status, .fullyConsumed)
        XCTAssertEqual(progress.percentUsed, 100)
        XCTAssertEqual(progress.visualProgress, 1)
        XCTAssertEqual(progress.budgetRemaining, money(0))
        XCTAssertNil(progress.overBudgetAmount)
    }

    func testExceededPreservesActualValuesAndClampsOnlyTheBar() throws {
        let progress = try XCTUnwrap(BudgetProgress(budget: money(40_000), summary: summary(spend: 45_000, remaining: -5_000, overBudget: true)))
        XCTAssertEqual(progress.status, .exceeded)
        XCTAssertEqual(progress.percentUsed, Decimal(string: "112.5"))
        XCTAssertEqual(progress.visualProgress, 1)
        XCTAssertEqual(progress.budgetRemaining, money(-5_000))
        XCTAssertEqual(progress.overBudgetAmount, money(5_000))
        XCTAssertEqual(progress.percentText(locale: enUS), "112.5%")
        XCTAssertEqual(progress.spokenPercentText(locale: enUS), "113%")
    }

    func testLargeSpendingDoesNotOverflowPresentationMath() throws {
        let progress = try XCTUnwrap(BudgetProgress(budget: money(1), summary: summary(spend: 200_000_000, remaining: 1 - 200_000_000, overBudget: true)))
        XCTAssertEqual(progress.visualProgress, 1)
        XCTAssertEqual(progress.percentUsed, Decimal(string: "20000000000"))
        XCTAssertEqual(progress.overBudgetAmount, money(199_999_999))
    }
}
