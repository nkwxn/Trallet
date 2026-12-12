import XCTest
@testable import Trallet

final class TransactionGrouperTests: XCTestCase {
    private let usd = CurrencyMetadata(code: "USD")!

    private func entry(date: Date?, id: UUID = UUID(), updatedAt: Date? = nil, amount: Int64 = 100) -> LedgerEntry {
        LedgerEntry(
            id: id,
            kind: .cashExpense,
            amount: Money(minorUnits: amount, currency: usd),
            category: "Food",
            date: date,
            createdAt: date,
            updatedAt: updatedAt,
            paymentMethod: .cash,
            notes: nil,
            rateSnapshot: nil,
            location: nil,
            attachmentIDs: [],
            hasAnomaly: false
        )
    }

    private func day(_ dayOffset: Int) -> Date {
        Calendar(identifier: .gregorian).date(byAdding: .day, value: dayOffset, to: Date(timeIntervalSince1970: 1_700_000_000))!
    }

    func testNilDateEntriesNeverCrashAndAreKept() {
        let entries = [entry(date: day(0)), entry(date: nil), entry(date: day(-1))]
        let sections = TransactionGrouper.sections(for: entries)
        XCTAssertEqual(sections.count, 3)
        XCTAssertEqual(sections.last?.day, nil)
        XCTAssertEqual(sections.last?.entries.count, 1)
        XCTAssertEqual(sections.flatMap { $0.entries }.count, 3)
    }

    func testSectionsAreNewestFirst() {
        let entries = [entry(date: day(0)), entry(date: day(1)), entry(date: day(-1))]
        let sections = TransactionGrouper.sections(for: entries)
        XCTAssertEqual(sections.count, 3)
        let days = sections.compactMap { $0.day }
        XCTAssertEqual(days, days.sorted(by: >))
    }

    func testSameDayEntriesStayTogetherAndStable() {
        let first = UUID()
        let second = UUID()
        let entries = [
            entry(date: day(0), id: first, updatedAt: day(0)),
            entry(date: day(0), id: second, updatedAt: day(1)),
            entry(date: day(0), amount: 200)
        ]
        let sections = TransactionGrouper.sections(for: entries)
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections[0].entries.count, 3)

        let repeated = TransactionGrouper.sections(for: entries)
        XCTAssertEqual(sections, repeated)

        // Most recently updated entry sorts first within the day.
        XCTAssertEqual(sections[0].entries.first?.id, second)
    }

    func testGroupingUsesCalendarDayBoundaries() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let lateEvening = Date(timeIntervalSince1970: 1_700_006_000)   // 2023-11-15 22:33 UTC
        let nextMorning = Date(timeIntervalSince1970: 1_700_010_000)   // 2023-11-16 03:33 UTC
        let sections = TransactionGrouper.sections(for: [entry(date: lateEvening), entry(date: nextMorning)], calendar: calendar)
        XCTAssertEqual(sections.count, 2)
    }

    func testEmptyInputProducesNoSections() {
        XCTAssertTrue(TransactionGrouper.sections(for: []).isEmpty)
    }
}
