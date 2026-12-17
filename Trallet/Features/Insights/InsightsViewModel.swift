//
//  InsightsViewModel.swift
//  Trallet
//
//  Presentation state for the read-only SwiftUI Insights screen. Always loads
//  committed wallet data from the complete ledger, never from active history
//  search or filter state.
//

import Foundation
import Observation

@MainActor
@Observable
final class InsightsViewModel {
    enum State: Equatable {
        case loading
        case loaded(SpendingReport, WalletSnapshot)
        case failed(String)
    }

    private let walletID: UUID
    private let walletProvider: () throws -> WalletSnapshot?
    private let ledgerProvider: () throws -> [LedgerEntry]
    private let calendar: Calendar
    private var hasLoaded = false

    private(set) var state: State = .loading

    init(
        walletID: UUID,
        walletProvider: @escaping () throws -> WalletSnapshot?,
        ledgerProvider: @escaping () throws -> [LedgerEntry],
        calendar: Calendar = .current
    ) {
        self.walletID = walletID
        self.walletProvider = walletProvider
        self.ledgerProvider = ledgerProvider
        self.calendar = calendar
    }

    func refresh() {
        if !hasLoaded {
            state = .loading
        }
        do {
            guard let wallet = try walletProvider(), wallet.id == walletID else {
                hasLoaded = true
                state = .failed("This wallet is no longer available.")
                return
            }
            let entries = try ledgerProvider()
            let report = try SpendingReportCalculator.report(
                wallet: wallet,
                entries: entries,
                calendar: calendar
            )
            hasLoaded = true
            state = .loaded(report, wallet)
        } catch {
            hasLoaded = true
            state = .failed("Couldn't load insights. Your transactions are unchanged. Please try again.")
        }
    }
}
