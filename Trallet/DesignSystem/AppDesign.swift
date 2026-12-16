//
//  AppDesign.swift
//  Trallet
//
//  Shared layout and typography tokens. Reference sizes are not fixed layout
//  requirements: SwiftUI uses semantic text styles and UIKit scales with
//  Dynamic Type through preferredFont/UIFontMetrics.
//

import SwiftUI
import UIKit

enum AppSpacing {
    static let extraSmall: CGFloat = 4
    static let small: CGFloat = 8
    static let mediumSmall: CGFloat = 12
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let extraLarge: CGFloat = 32
    static let section: CGFloat = 40

    static let pageInset: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let relatedRow: CGFloat = 8
    static let sectionGap: CGFloat = 24
}

enum AppRadius {
    static let input: CGFloat = 12
    static let card: CGFloat = 16
    static let compactTile: CGFloat = 12
}

enum AppMetrics {
    static let minimumTouchTarget: CGFloat = 44
}

enum AppTypography {
    // MARK: - SwiftUI

    static let navigationTitle = Font.largeTitle.weight(.bold)
    static let money = Font.title.weight(.semibold).monospacedDigit()
    static let amount = Font.title2.weight(.semibold).monospacedDigit()
    static let sectionHeading = Font.title3.weight(.semibold)
    static let rowTitle = Font.body
    static let rowButton = Font.body.weight(.semibold)
    static let supportingValue = Font.subheadline
    static let metadata = Font.footnote
    static let caption = Font.caption

    // MARK: - UIKit

    static func uiFont(_ style: UIFont.TextStyle, weight: UIFont.Weight? = nil, scaledForMoney: Bool = false) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        var font = base
        if let weight = weight {
            font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
            font = UIFontMetrics(forTextStyle: style).scaledFont(for: font)
        }
        if scaledForMoney {
            let descriptor = font.fontDescriptor.addingAttributes([
                .featureSettings: [[UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
                                    UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector]]
            ])
            font = UIFont(descriptor: descriptor, size: font.pointSize)
        }
        return font
    }

    static func apply(_ label: UILabel, style: UIFont.TextStyle, weight: UIFont.Weight? = nil, monospacedDigits: Bool = false) {
        label.font = uiFont(style, weight: weight, scaledForMoney: monospacedDigits)
        label.adjustsFontForContentSizeCategory = true
    }
}
