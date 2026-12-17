//
//  AppearancePreference+UIKit.swift
//  Trallet
//
//  Maps the Foundation-only appearance preference onto the one authoritative
//  UIKit window style mechanism shared by UIKit and hosted SwiftUI content.
//

import UIKit

extension AppearancePreference {
    var uiUserInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}
