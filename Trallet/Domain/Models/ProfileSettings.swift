//
//  ProfileSettings.swift
//  Trallet
//
//  Local-only personalization preferences. Foundation-only value type.
//  No account, identity or sensitive information is stored.
//

import Foundation

enum AppearancePreference: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var detail: String {
        switch self {
        case .system: return "Matches your device appearance."
        case .light: return "Always use the light appearance."
        case .dark: return "Always use the dark appearance."
        }
    }
}

struct ProfileSettings: Equatable {
    /// Centralized UserDefaults keys. `homeCurrency` is the legacy key kept
    /// unchanged so existing preferences keep working without migration.
    enum Keys {
        static let displayName = "profile.displayName"
        static let appearance = "profile.appearance"
        static let homeCurrency = "homeCurrency"
    }

    static let `default` = ProfileSettings()

    var displayName: String?
    var homeCurrency: CurrencyMetadata?
    var appearance: AppearancePreference

    init(
        displayName: String? = nil,
        homeCurrency: CurrencyMetadata? = nil,
        appearance: AppearancePreference = .system
    ) {
        self.displayName = Self.normalizedName(displayName)
        self.homeCurrency = homeCurrency
        self.appearance = appearance
    }

    /// Trims surrounding whitespace; an empty result means "no display name".
    static func normalizedName(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
