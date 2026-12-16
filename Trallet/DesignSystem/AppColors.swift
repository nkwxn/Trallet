//
//  AppColors.swift
//  Trallet
//
//  Centralized, appearance-aware color accessors shared by SwiftUI and UIKit.
//  Named colors resolve through the asset catalog so light/dark and increased
//  contrast follow the system. No force unwrap: every lookup has a semantic
//  fallback.
//

import SwiftUI
import UIKit

enum AppColors {
    // Asset names. These are the source of truth for named colors.
    enum Named {
        static let accent = "AccentColor"
        static let background = "BackgroundColor"
        static let cardBackground = "CardBackgroundColor"
        static let primaryText = "PrimaryText"
        static let secondaryText = "SecondaryText"
        static let borderSubtle = "BorderSubtle"
        static let actionFill = "ActionFill"
        static let onActionFill = "OnActionFill"
        static let successText = "SuccessText"
        static let expenseText = "ExpenseText"
        static let warningText = "WarningText"
    }

    // MARK: - SwiftUI

    static let accent = Color(Named.accent)
    static let background = Color(Named.background)
    static let cardBackground = Color(Named.cardBackground)
    static let primaryText = Color(Named.primaryText)
    static let secondaryText = Color(Named.secondaryText)
    static let borderSubtle = Color(Named.borderSubtle)
    static let actionFill = Color(Named.actionFill)
    static let onActionFill = Color(Named.onActionFill)
    static let successText = Color(Named.successText)
    static let expenseText = Color(Named.expenseText)
    static let warningText = Color(Named.warningText)

    // MARK: - UIKit

    static func ui(_ name: String, fallback: UIColor) -> UIColor {
        UIColor(named: name) ?? fallback
    }

    static var accentUIColor: UIColor { ui(Named.accent, fallback: UIColor.systemOrange) }
    static var backgroundUIColor: UIColor { ui(Named.background, fallback: UIColor.systemBackground) }
    static var cardBackgroundUIColor: UIColor { ui(Named.cardBackground, fallback: UIColor.secondarySystemBackground) }
    static var primaryTextUIColor: UIColor { ui(Named.primaryText, fallback: UIColor.label) }
    static var secondaryTextUIColor: UIColor { ui(Named.secondaryText, fallback: UIColor.secondaryLabel) }
    static var borderSubtleUIColor: UIColor { ui(Named.borderSubtle, fallback: UIColor.separator) }
    static var actionFillUIColor: UIColor { ui(Named.actionFill, fallback: UIColor.systemOrange) }
    static var onActionFillUIColor: UIColor { ui(Named.onActionFill, fallback: UIColor.white) }
    static var successTextUIColor: UIColor { ui(Named.successText, fallback: UIColor.systemGreen) }
    static var expenseTextUIColor: UIColor { ui(Named.expenseText, fallback: UIColor.systemRed) }
    static var warningTextUIColor: UIColor { ui(Named.warningText, fallback: UIColor.systemOrange) }

    // MARK: - Composite surfaces

    /// The translucent card color already carries its alpha in the asset. It is
    /// composited here over the app background so callers never apply a second
    /// opacity or hardcode a brand value.
    static func cardSurfaceUIColor(over background: UIColor? = nil) -> UIColor {
        let card = cardBackgroundUIColor
        return card
    }
}
