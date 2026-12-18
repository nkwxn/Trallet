//
//  ProfileViewModel.swift
//  Trallet
//
//  Presentation state for the local Profile and preferences screen.
//

import Foundation
import Observation

@MainActor
@Observable
final class ProfileViewModel {
    enum ResetState: Equatable {
        case idle
        case resetting
        case failed(String)
        case completedWithWarnings(pendingCleanupCount: Int)
    }

    private let settings: SettingsService
    private let dataReset: DataResetService
    private let onResetCompleted: () -> Void

    private(set) var profile: ProfileSettings

    /// Text field draft. The service stores the trimmed value; the draft keeps
    /// exactly what the user typed so spaces can be entered inside a name.
    var nameDraft: String {
        didSet {
            guard nameDraft != oldValue else { return }
            settings.setDisplayName(nameDraft)
        }
    }

    var isConfirmingReset = false
    private(set) var resetState: ResetState = .idle

    init(
        settings: SettingsService,
        dataReset: DataResetService,
        onResetCompleted: @escaping () -> Void = {}
    ) {
        self.settings = settings
        self.dataReset = dataReset
        self.onResetCompleted = onResetCompleted
        self.profile = settings.profile
        self.nameDraft = settings.profile.displayName ?? ""
        settings.observe(owner: self) { [weak self] newProfile in
            self?.apply(newProfile)
        }
    }

    // MARK: - Derived state

    var greeting: String {
        if let name = profile.displayName {
            return String(format: NSLocalizedString("Welcome back, %@", comment: "Profile greeting with display name"), name)
        }
        return NSLocalizedString("Welcome to Trallet", comment: "Profile greeting without display name")
    }

    var initials: String? {
        guard let name = profile.displayName else { return nil }
        let words = name.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let letters = words.prefix(2).compactMap { $0.first }
        guard !letters.isEmpty else { return nil }
        return String(letters).uppercased()
    }

    var isResetting: Bool { resetState == .resetting }

    // MARK: - Preferences

    func setHomeCurrency(_ code: String?) {
        settings.setHomeCurrency(code.flatMap(CurrencyMetadata.init))
    }

    func setAppearance(_ appearance: AppearancePreference) {
        settings.setAppearance(appearance)
    }

    // MARK: - Reset

    func confirmReset() {
        guard !isResetting, !dataReset.isResetting else { return }
        resetState = .resetting
        do {
            switch try dataReset.resetAllData() {
            case .completed:
                resetState = .idle
                onResetCompleted()
            case .completedWithWarnings(let pendingCleanupCount):
                resetState = .completedWithWarnings(pendingCleanupCount: pendingCleanupCount)
            }
        } catch DataResetError.ledgerDeletionFailed {
            resetState = .failed("Nothing was deleted. Please try again.")
        } catch DataResetError.verificationFailed {
            resetState = .failed("Some financial records could not be removed. Please try again.")
        } catch DataResetError.storageUnavailable {
            resetState = .failed("Your data isn't available right now. Nothing was deleted. Please try again.")
        } catch {
            resetState = .failed("Nothing was deleted. Please try again.")
        }
    }

    func dismissResetOutcome() {
        switch resetState {
        case .failed, .completedWithWarnings:
            resetState = .idle
        case .idle, .resetting:
            break
        }
    }

    // MARK: - Private

    private func apply(_ newProfile: ProfileSettings) {
        profile = newProfile
        if ProfileSettings.normalizedName(nameDraft) != newProfile.displayName {
            nameDraft = newProfile.displayName ?? ""
        }
    }
}
