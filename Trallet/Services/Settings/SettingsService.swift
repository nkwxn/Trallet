//
//  SettingsService.swift
//  Trallet
//
//  Single owner of Profile preferences in UserDefaults. Both UIKit and SwiftUI
//  read and write through this service; views never touch keys directly.
//

import Foundation
import Observation

@MainActor
final class SettingsService {
    private let defaults: UserDefaults
    private struct Observer {
        weak var owner: AnyObject?
        let handler: (ProfileSettings) -> Void
    }
    private var observers: [UUID: Observer] = [:]

    private(set) var profile: ProfileSettings

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.profile = Self.decode(from: defaults)
    }

    // MARK: - Updates

    func setDisplayName(_ name: String?) {
        let normalized = ProfileSettings.normalizedName(name)
        guard normalized != profile.displayName else { return }
        if let normalized = normalized {
            defaults.set(normalized, forKey: ProfileSettings.Keys.displayName)
        } else {
            defaults.removeObject(forKey: ProfileSettings.Keys.displayName)
        }
        publish(ProfileSettings(displayName: normalized, homeCurrency: profile.homeCurrency, appearance: profile.appearance))
    }

    func setHomeCurrency(_ currency: CurrencyMetadata?) {
        guard currency != profile.homeCurrency else { return }
        if let currency = currency {
            defaults.set(currency.code, forKey: ProfileSettings.Keys.homeCurrency)
        } else {
            defaults.removeObject(forKey: ProfileSettings.Keys.homeCurrency)
        }
        publish(ProfileSettings(displayName: profile.displayName, homeCurrency: currency, appearance: profile.appearance))
    }

    func setAppearance(_ appearance: AppearancePreference) {
        guard appearance != profile.appearance else { return }
        defaults.set(appearance.rawValue, forKey: ProfileSettings.Keys.appearance)
        publish(ProfileSettings(displayName: profile.displayName, homeCurrency: profile.homeCurrency, appearance: appearance))
    }

    /// Removes only Trallet's own preference keys. The defaults domain is never
    /// cleared wholesale, so unrelated configuration is untouched.
    func restoreDefaults() {
        for key in [ProfileSettings.Keys.displayName, ProfileSettings.Keys.homeCurrency, ProfileSettings.Keys.appearance] {
            defaults.removeObject(forKey: key)
        }
        publish(.default)
    }

    // MARK: - Observation

    /// Registers a handler that runs on every published change. The entry is
    /// dropped automatically once `owner` is deallocated.
    func observe(owner: AnyObject, handler: @escaping (ProfileSettings) -> Void) {
        observers = observers.filter { $0.value.owner != nil }
        observers[UUID()] = Observer(owner: owner, handler: handler)
    }

    // MARK: - Decoding

    /// Reads persisted values defensively: missing or malformed entries fall
    /// back to defaults and a valid legacy `homeCurrency` value is reused.
    static func decode(from defaults: UserDefaults) -> ProfileSettings {
        let name = ProfileSettings.normalizedName(defaults.string(forKey: ProfileSettings.Keys.displayName))
        let currency = defaults.string(forKey: ProfileSettings.Keys.homeCurrency).flatMap { CurrencyMetadata(code: $0) }
        let appearance = defaults.string(forKey: ProfileSettings.Keys.appearance)
            .flatMap(AppearancePreference.init(rawValue:)) ?? .system
        return ProfileSettings(displayName: name, homeCurrency: currency, appearance: appearance)
    }

    private func publish(_ newProfile: ProfileSettings) {
        profile = newProfile
        for observer in observers.values {
            observer.handler(newProfile)
        }
    }
}
