//
//  TransactionGrouper.swift
//  Trallet
//
//  Safe, deterministic history grouping. Calendar-based day sections replace
//  the legacy formatted-string grouping that crashed on missing dates.
//

import Foundation

struct TransactionDaySection: Equatable {
    /// `nil` marks the trailing unknown-date section for legacy records.
    let day: Date?
    let entries: [LedgerEntry]
}

enum TransactionGrouper {
    /// Groups entries into newest-first day sections using the calendar's
    /// timezone. Undated legacy entries are collected into a trailing section;
    /// they are never dropped or assigned fabricated dates.
    static func sections(for entries: [LedgerEntry], calendar: Calendar = .current) -> [TransactionDaySection] {
        let dated = entries.filter { $0.date != nil }
        let undated = entries.filter { $0.date == nil }

        let sortedDated = dated.sorted { lhs, rhs in
            compareDescending(lhs, rhs)
        }

        var sections: [TransactionDaySection] = []
        var currentDay: Date?
        var currentEntries: [LedgerEntry] = []

        for entry in sortedDated {
            let day = calendar.startOfDay(for: entry.date!)
            if currentDay == nil || day != currentDay {
                if let existingDay = currentDay {
                    sections.append(TransactionDaySection(day: existingDay, entries: currentEntries))
                }
                currentDay = day
                currentEntries = [entry]
            } else {
                currentEntries.append(entry)
            }
        }
        if let existingDay = currentDay {
            sections.append(TransactionDaySection(day: existingDay, entries: currentEntries))
        }

        if !undated.isEmpty {
            let sortedUndated = undated.sorted { compareDescending($0, $1) }
            sections.append(TransactionDaySection(day: nil, entries: sortedUndated))
        }
        return sections
    }

    /// Newest first; ties fall back to the most recent update/creation and then
    /// the stable UUID so repeated grouping is deterministic.
    private static func compareDescending(_ lhs: LedgerEntry, _ rhs: LedgerEntry) -> Bool {
        if let left = lhs.date, let right = rhs.date, left != right {
            return left > right
        }
        let leftStamp = lhs.updatedAt ?? lhs.createdAt ?? lhs.date ?? .distantPast
        let rightStamp = rhs.updatedAt ?? rhs.createdAt ?? rhs.date ?? .distantPast
        if leftStamp != rightStamp {
            return leftStamp > rightStamp
        }
        return lhs.id.uuidString > rhs.id.uuidString
    }
}
