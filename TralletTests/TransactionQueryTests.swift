import CoreData
import XCTest
@testable import Trallet

final class TransactionQueryTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!

    private func makeEntry(
        category: String = "Food",
        notes: String? = nil,
        kind: TransactionKind = .cashExpense,
        method: PaymentMethod? = .cash,
        date: Date? = SyntheticData.baseDate
    ) -> LedgerEntry {
        LedgerEntry(
            id: UUID(),
            kind: kind,
            amount: Money(minorUnits: 100, currency: usd),
            category: category,
            date: date,
            createdAt: date,
            updatedAt: date,
            paymentMethod: method,
            notes: notes,
            rateSnapshot: nil,
            location: nil,
            attachmentIDs: [],
            hasAnomaly: false
        )
    }

    private func day(_ offset: Int) -> Date {
        Calendar(identifier: .gregorian).date(
            byAdding: .day,
            value: offset,
            to: Calendar(identifier: .gregorian).startOfDay(for: SyntheticData.baseDate)
        )!
    }

    // MARK: - Search

    func testCategorySearchIsPartialAndCaseInsensitive() {
        let query = TransactionQuery(searchText: "  foo  ")
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(category: "Food"), query: query))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(category: "Transport"), query: query))
    }

    func testNotesSearchMatchesPartialText() {
        let query = TransactionQuery(searchText: "synthetic")
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(notes: "A synthetic note"), query: query))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(category: "Food", notes: nil), query: query))
    }

    func testEmptySearchKeepsEverything() {
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(), query: TransactionQuery()))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(category: "Souvenirs"), query: TransactionQuery(searchText: "")))
    }

    func testCustomCategoryNameIsSearchable() {
        let query = TransactionQuery(searchText: "souvenir")
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(category: "Souvenirs"), query: query))
    }

    // MARK: - Kind and method

    func testExpenseKindFilterExcludesFunding() {
        let expenses = TransactionQuery(kinds: [.cashExpense, .cardExpense])
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(kind: .cashExpense), query: expenses))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(kind: .cardExpense, method: .card), query: expenses))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(kind: .topUp, method: nil), query: expenses))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(kind: .openingBalance, method: nil), query: expenses))
    }

    func testTopUpAndOpeningFilters() {
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(kind: .topUp, method: nil), query: TransactionQuery(kinds: [.topUp])))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(kind: .openingBalance, method: nil), query: TransactionQuery(kinds: [.openingBalance])))
    }

    func testCategoryFilterIsExactWithinDimension() {
        let query = TransactionQuery(categories: ["Food", "Souvenirs"])
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(category: "Food"), query: query))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(category: "Souvenirs"), query: query))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(category: "Transport"), query: query))
    }

    func testCashMethodIncludesFundingButCardExcludesIt() {
        let cash = TransactionQuery(paymentMethods: [.cash])
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(method: .cash), query: cash))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(kind: .topUp, method: nil), query: cash))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(kind: .cardExpense, method: .card), query: cash))

        let card = TransactionQuery(paymentMethods: [.card])
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: makeEntry(kind: .cardExpense, method: .card), query: card))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(kind: .topUp, method: nil), query: card))
    }

    // MARK: - Dates

    func testDateRangeIsInclusiveOfBothCalendarDays() {
        let first = makeEntry(date: day(0))
        let last = makeEntry(date: day(0).addingTimeInterval(23 * 60 * 60))
        let query = TransactionQuery(startDate: day(0), endDate: day(0))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: first, query: query))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: last, query: query))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(date: day(1)), query: query))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(date: day(-1)), query: query))
    }

    func testUndatedEntriesExcludedByDateBoundsButRetainedOtherwise() {
        let undated = makeEntry(date: nil)
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: undated, query: TransactionQuery()))
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: undated, query: TransactionQuery(kinds: [.cashExpense])))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: undated, query: TransactionQuery(startDate: day(-1), endDate: day(1))))
    }

    func testDateRangeSpansDaylightSavingBoundaryUsingCalendar() throws {
        let range = try XCTUnwrap(TransactionQueryMatcher.dayRange(query: TransactionQuery(startDate: day(0), endDate: day(1))))
        XCTAssertEqual(range.lowerBound, Calendar.current.startOfDay(for: day(0)))
        XCTAssertEqual(range.upperBound, Calendar.current.startOfDay(for: day(2)))
    }

    // MARK: - Combination

    func testCombinedDimensionsAllMustMatch() {
        let match = makeEntry(category: "Food", notes: "Dinner", kind: .cardExpense, method: .card)
        let query = TransactionQuery(
            searchText: "dinner",
            kinds: [.cardExpense],
            categories: ["Food"],
            paymentMethods: [.card],
            startDate: day(0),
            endDate: day(0)
        )
        XCTAssertTrue(TransactionQueryMatcher.matches(entry: match, query: query))
        XCTAssertFalse(TransactionQueryMatcher.matches(entry: makeEntry(category: "Food", notes: "Dinner", kind: .cashExpense, method: .cash), query: query))
    }

    func testResetOfFiltersKeepsOnlySearchText() {
        let query = TransactionQuery(searchText: "food", kinds: [.cashExpense], categories: ["Food"])
        let reset = query.resettingFilters()
        XCTAssertEqual(reset, TransactionQuery(searchText: "food"))
        XCTAssertTrue(reset.hasActiveFilters)
        XCTAssertTrue(reset.kinds.isEmpty)
        XCTAssertTrue(reset.categories.isEmpty)

        let cleared = TransactionQuery(searchText: "", kinds: [.cashExpense]).resettingFilters()
        XCTAssertFalse(cleared.hasActiveFilters)
    }

    // MARK: - History ordering and isolation

    func testHistoryIsNewestFirstAndDeterministicForEqualDates() throws {
        let container = TestStoreFactory.inMemoryContainer()
        let helper = CoreDataHelper(context: container.viewContext)
        let wallet = SyntheticData.wallet(helper: helper, name: "Ordering Trip", openingCash: 100)
        _ = SyntheticData.transaction(helper: helper, wallet: wallet, category: "Older", date: day(0), amount: 1)
        _ = SyntheticData.transaction(helper: helper, wallet: wallet, category: "Newer", date: day(2), amount: 2)
        _ = SyntheticData.transaction(helper: helper, wallet: wallet, category: "SameA", date: day(1), amount: 3)
        _ = SyntheticData.transaction(helper: helper, wallet: wallet, category: "SameB", date: day(1), amount: 4)

        let headers = helper.getTransactionsHeader(for: wallet).compactMap { $0 }
        XCTAssertEqual(headers, headers.sorted(by: >))
        let newest = Calendar.current.startOfDay(for: day(2))
        let older = Calendar.current.startOfDay(for: day(0))
        let newestIndex = try XCTUnwrap(headers.firstIndex(of: newest))
        let olderIndex = try XCTUnwrap(headers.firstIndex(of: older))
        XCTAssertLessThan(newestIndex, olderIndex)

        let firstPass = helper.readAllTransactions(for: wallet)
        let secondPass = helper.readAllTransactions(for: wallet)
        XCTAssertEqual(firstPass.map { $0.map { $0.id } }, secondPass.map { $0.map { $0.id } })
    }

    func testHistorySupportsOldestFirstOrdering() throws {
        let container = TestStoreFactory.inMemoryContainer()
        let helper = CoreDataHelper(context: container.viewContext)
        let wallet = SyntheticData.wallet(helper: helper, name: "Sort Trip", openingCash: 100)
        _ = SyntheticData.transaction(helper: helper, wallet: wallet, category: "Older", date: day(0), amount: 1)
        _ = SyntheticData.transaction(helper: helper, wallet: wallet, category: "Newer", date: day(2), amount: 2)

        let headers = helper.getTransactionsHeader(for: wallet, sortOrder: .oldestFirst).compactMap { $0 }
        let older = Calendar.current.startOfDay(for: day(0))
        let newer = Calendar.current.startOfDay(for: day(2))
        let olderIndex = try XCTUnwrap(headers.firstIndex(of: older))
        let newerIndex = try XCTUnwrap(headers.firstIndex(of: newer))
        XCTAssertLessThan(olderIndex, newerIndex)
    }

    func testRepositoryQueryIsWalletScoped() throws {        let container = TestStoreFactory.inMemoryContainer()
        let repository = CoreDataLedgerRepository(context: container.viewContext)
        let walletA = try repository.createWallet(WalletDraft(name: "A", currency: usd, openingBalance: Money(minorUnits: 100_00, currency: usd)))
        let walletB = try repository.createWallet(WalletDraft(name: "B", currency: usd, openingBalance: Money(minorUnits: 100_00, currency: usd)))

        let draft = TransactionDraft(
            walletID: walletA.id,
            kind: .cashExpense,
            amount: Money(minorUnits: 25_00, currency: usd),
            category: "Food",
            date: SyntheticData.baseDate
        )
        _ = try repository.createTransaction(draft)

        XCTAssertEqual(try repository.transactions(forWallet: walletA.id, matching: TransactionQuery()).count, 2)
        XCTAssertEqual(try repository.transactions(forWallet: walletB.id, matching: TransactionQuery()).count, 1)
        XCTAssertTrue(try repository.transactions(forWallet: walletB.id, matching: TransactionQuery(searchText: "food")).isEmpty)
    }
}
