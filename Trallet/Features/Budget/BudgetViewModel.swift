//
//  BudgetViewModel.swift
//  Trallet
//
//  Presentation state for the SwiftUI per-wallet budget editor. All committed
//  and preview values come from the shared repository and LedgerCalculator;
//  this type only parses the draft and forwards commands.
//

import Foundation
import Observation

@MainActor
@Observable
final class BudgetViewModel {
    enum Phase: Equatable {
        case editing
        case saving
        case removing
    }

    private let walletID: UUID
    private let walletRepository: WalletRepositoryProtocol
    private let ledgerProvider: () throws -> [LedgerEntry]
    private let locale: Locale
    private let formatter: MoneyFormatter

    private(set) var wallet: WalletSnapshot
    private var entries: [LedgerEntry] = []

    private(set) var phase: Phase = .editing
    private(set) var errorMessage: String?
    private(set) var draft: Money?
    private(set) var validationMessage: String?
    private(set) var preview: BudgetProgress?

    private var initialDraftText: String
    var draftText: String {
        didSet {
            guard draftText != oldValue else { return }
            errorMessage = nil
            updateDraft()
        }
    }

    var isReadOnly: Bool { wallet.isArchived }
    var hasUnsavedChanges: Bool { draftText != initialDraftText }
    var hasBudget: Bool { wallet.budget != nil }
    var canSave: Bool {
        guard !isReadOnly, phase == .editing, let draft = draft else { return false }
        return draft != wallet.budget
    }
    var canRemove: Bool {
        !isReadOnly && hasBudget && phase == .editing
    }

    init(
        wallet: WalletSnapshot,
        walletRepository: WalletRepositoryProtocol,
        ledgerProvider: @escaping () throws -> [LedgerEntry],
        locale: Locale = .current
    ) {
        self.walletID = wallet.id
        self.wallet = wallet
        self.walletRepository = walletRepository
        self.ledgerProvider = ledgerProvider
        self.locale = locale
        self.formatter = MoneyFormatter(locale: locale)
        let initial = wallet.budget.map { MoneyFormatter(locale: locale).editableString(from: $0) } ?? ""
        self.initialDraftText = initial
        self.draftText = initial
        reloadLedger()
        updateDraft()
    }

    // MARK: - Commands

    @discardableResult
    func save() -> Bool {
        guard !isReadOnly, phase == .editing else { return false }
        guard let draft = draft else {
            if draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                validationMessage = NSLocalizedString("Enter a budget amount.", comment: "Budget validation: empty")
            }
            return false
        }
        guard draft.minorUnits > 0 else {
            validationMessage = NSLocalizedString("Budget must be greater than zero.", comment: "Budget validation: positive amount")
            return false
        }
        guard draft.currency.code == wallet.currency.code else {
            validationMessage = String(format: NSLocalizedString("Enter the budget in %@.", comment: "Budget validation: currency code"), wallet.currency.code)
            return false
        }
        phase = .saving
        errorMessage = nil
        do {
            try walletRepository.setBudget(id: walletID, budget: draft)
        } catch {
            phase = .editing
            errorMessage = Self.failureMessage(for: error)
            return false
        }
        phase = .editing
        refreshAfterCommit()
        return true
    }

    @discardableResult
    func removeBudget() -> Bool {
        guard !isReadOnly, hasBudget, phase == .editing else { return false }
        phase = .removing
        errorMessage = nil
        do {
            try walletRepository.setBudget(id: walletID, budget: nil)
        } catch {
            phase = .editing
            errorMessage = Self.failureMessage(for: error)
            return false
        }
        phase = .editing
        refreshAfterCommit()
        return true
    }

    // MARK: - Draft handling

    private func updateDraft() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            draft = nil
            validationMessage = nil
            preview = nil
            return
        }
        do {
            let parsed = try Money.parse(trimmed, currency: wallet.currency, locale: locale, allowsNegative: false)
            guard parsed.minorUnits > 0 else {
                draft = nil
                preview = nil
                validationMessage = NSLocalizedString("Budget must be greater than zero.", comment: "Budget validation: positive amount")
                return
            }
            draft = parsed
            validationMessage = nil
            preview = makePreview(budget: parsed)
        } catch let error as MoneyError {
            draft = nil
            preview = nil
            validationMessage = Self.validationMessage(for: error, currency: wallet.currency)
        } catch {
            draft = nil
            preview = nil
            validationMessage = NSLocalizedString("Enter a valid amount greater than zero.", comment: "Budget validation: invalid amount")
        }
    }

    /// Authoritative preview for the draft budget: the same ledger calculator
    /// used for committed values, configured with the draft instead of the
    /// stored budget.
    private func makePreview(budget: Money) -> BudgetProgress? {
        let configuration = LedgerCalculator.WalletConfiguration(
            currency: wallet.currency,
            budget: budget,
            cardLimit: wallet.cardLimit,
            cardLimitCurrency: wallet.cardLimitCurrency
        )
        guard let summary = try? LedgerCalculator.summary(entries: entries, configuration: configuration) else {
            return nil
        }
        return BudgetProgress(budget: budget, summary: summary)
    }

    private func reloadLedger() {
        do {
            entries = try ledgerProvider()
        } catch {
            entries = []
        }
    }

    private func refreshAfterCommit() {
        if let updated = try? walletRepository.wallet(id: walletID) {
            wallet = updated
        }
        reloadLedger()
        let committed = wallet.budget.map { formatter.editableString(from: $0) } ?? ""
        initialDraftText = committed
        if draftText != committed {
            draftText = committed
        }
        updateDraft()
    }

    // MARK: - Messages

    private static func validationMessage(for error: MoneyError, currency: CurrencyMetadata) -> String {
        switch error {
        case .fractionalDigitsExceeded(let maximum):
            return maximum == 0
                ? String(format: NSLocalizedString("%@ amounts cannot include decimal places.", comment: "Budget validation: zero-decimal currency"), currency.code)
                : String(format: NSLocalizedString("Use at most %ld decimal places for %@.", comment: "Budget validation: decimal places limit"), maximum, currency.code)
        case .overflow:
            return NSLocalizedString("That amount is too large.", comment: "Budget validation: overflow")
        case .negativeAmountNotAllowed:
            return NSLocalizedString("Budget must be greater than zero.", comment: "Budget validation: positive amount")
        default:
            return NSLocalizedString("Enter a valid amount greater than zero.", comment: "Budget validation: invalid amount")
        }
    }

    private static func failureMessage(for error: Error) -> String {
        guard let repositoryError = error as? RepositoryError else {
            return NSLocalizedString("Your budget couldn't be saved. Nothing was changed. Please try again.", comment: "Budget save failure") 
        }
        switch repositoryError {
        case .archivedReadOnly:
            return NSLocalizedString("This wallet is archived. Restore it to change its budget.", comment: "Budget failure: archived wallet")
        case .notFound:
            return NSLocalizedString("This wallet is no longer available.", comment: "Budget failure: wallet unavailable")
        case .validation(.amountCurrencyMismatch):
            return NSLocalizedString("The budget must use the wallet's currency.", comment: "Budget failure: currency mismatch")
        case .validation(.nonPositiveAmount):
            return NSLocalizedString("Budget must be greater than zero.", comment: "Budget validation: positive amount")
        default:
            return NSLocalizedString("Your budget couldn't be saved. Nothing was changed. Please try again.", comment: "Budget save failure")
        }
    }
}
