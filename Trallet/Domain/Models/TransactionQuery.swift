//
//  TransactionQuery.swift
//  Trallet
//
//  Pure value type describing an in-wallet transaction query. Search and filter
//  logic is separate from UIKit and SwiftUI presentation. Dates use inclusive
//  calendar-day semantics (start-inclusive, next-day-exclusive), never fixed
//  24-hour arithmetic.
//

import Foundation

/// User-selectable ordering for the UIKit history list. Defaults to newest
/// first; tie-breakers keep the order deterministic in both directions.
enum TransactionSortOrder: Equatable {
    case newestFirst
    case oldestFirst

    var title: String {
        switch self {
        case .newestFirst: return NSLocalizedString("Newest first", comment: "Sort order: newest transactions first")
        case .oldestFirst: return NSLocalizedString("Oldest first", comment: "Sort order: oldest transactions first")
        }
    }
}

struct TransactionQuery: Equatable {    var searchText: String = ""
    /// Empty means all transaction kinds. `cashExpense`+`cardExpense` is the
    /// "expenses" selection; funding kinds are explicit.
    var kinds: Set<TransactionKind> = []
    /// Empty means all categories. Exact match; search handles partial text.
    var categories: Set<String> = []
    /// Empty means all methods. `.cash` includes cash funding entries.
    var paymentMethods: Set<PaymentMethod> = []
    /// Inclusive first calendar day.
    var startDate: Date?
    /// Inclusive last calendar day. Matched as `< nextDayStart`.
    var endDate: Date?

    static let all = TransactionQuery()

    var normalizedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasActiveFilters: Bool {
        !normalizedSearchText.isEmpty
            || !kinds.isEmpty
            || !categories.isEmpty
            || !paymentMethods.isEmpty
            || startDate != nil
            || endDate != nil
    }

    /// Filter dimensions only; excludes search text so the filter control can
    /// reflect applied filters independently from typing.
    var hasActiveFilterDimensions: Bool {
        !kinds.isEmpty
            || !categories.isEmpty
            || !paymentMethods.isEmpty
            || startDate != nil
            || endDate != nil
    }

    var hasDateBounds: Bool { startDate != nil || endDate != nil }

    func resettingFilters() -> TransactionQuery {
        TransactionQuery(searchText: searchText)
    }
}

enum TransactionQueryMatcher {
    /// Matches one ledger entry against every combined query dimension.
    /// Legacy entries without a date are excluded only when a date bound is
    /// active; they remain visible in unfiltered and non-date queries.
    static func matches(
        entry: LedgerEntry,
        query: TransactionQuery,
        calendar: Calendar = .current
    ) -> Bool {
        // Search: category or notes, partial, case/diacritic insensitive.
        let search = query.normalizedSearchText
        if !search.isEmpty {
            let inCategory = entry.category.range(of: search, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            let inNotes = (entry.notes ?? "").range(of: search, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            // Custom category names live in `category`, so both are covered.
            if !inCategory && !inNotes { return false }
        }

        // Kinds.
        if !query.kinds.isEmpty && !query.kinds.contains(entry.kind) {
            return false
        }

        // Categories (multi-select OR within the dimension).
        if !query.categories.isEmpty && !query.categories.contains(entry.category) {
            return false
        }

        // Payment methods. Cash funding (opening/top-up) counts as cash.
        if !query.paymentMethods.isEmpty {
            let isCash: Bool
            switch entry.paymentMethod {
            case .cash: isCash = true
            case .card: isCash = false
            case nil: isCash = entry.kind.isFunding
            }
            let matchesCash = isCash && query.paymentMethods.contains(.cash)
            let matchesCard = !isCash && query.paymentMethods.contains(.card)
            if !matchesCash && !matchesCard { return false }
        }

        // Date range.
        if query.hasDateBounds {
            guard let date = entry.date, let range = dayRange(query: query, calendar: calendar) else {
                return false
            }
            if !range.contains(date) { return false }
        }

        return true
    }

    /// Start-inclusive, next-day-exclusive interval using Calendar arithmetic so
    /// timezone and daylight-saving transitions are respected.
    static func dayRange(query: TransactionQuery, calendar: Calendar = .current) -> Range<Date>? {
        guard query.startDate != nil || query.endDate != nil else { return nil }
        let upperBound: Date
        if let end = query.endDate {
            let endDay = calendar.startOfDay(for: end)
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: endDay) else { return nil }
            upperBound = nextDay
        } else {
            // No upper bound: allow all future matching entries by using a very
            // wide but finite bound based on the calendar.
            upperBound = calendar.date(byAdding: .year, value: 200, to: calendar.startOfDay(for: Date())) ?? Date.distantFuture
        }
        let lowerBound = query.startDate.map { calendar.startOfDay(for: $0) } ?? Date.distantPast
        guard lowerBound <= upperBound else { return nil }
        return lowerBound..<upperBound
    }

    /// Applies the query using the same deterministic ordering as history.
    static func filtered(
        entries: [LedgerEntry],
        query: TransactionQuery,
        calendar: Calendar = .current
    ) -> [LedgerEntry] {
        entries.filter { matches(entry: $0, query: query, calendar: calendar) }
    }
}
