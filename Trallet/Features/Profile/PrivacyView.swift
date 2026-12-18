//
//  PrivacyView.swift
//  Trallet
//
//  Plain-language statements that match the actual local-first architecture:
//  no account, no analytics, optional permissions, offline core tracking.
//

import SwiftUI

struct PrivacyView: View {
    private struct Item: Identifiable {
        let id = UUID()
        let symbol: String
        let title: String
        let detail: String
    }

    private let items: [Item] = [
        Item(
            symbol: "iphone",
            title: NSLocalizedString("Stored on this device", comment: "Privacy statement title"),
            detail: NSLocalizedString("Your wallets, transactions, budgets, receipts and saved places are stored on this device inside Trallet.", comment: "Privacy statement: local storage")
        ),
        Item(
            symbol: "person.crop.circle.badge.checkmark",
            title: NSLocalizedString("No account needed", comment: "Privacy statement title"),
            detail: NSLocalizedString("You don't need an account, and Trallet has no analytics, tracking or advertising.", comment: "Privacy statement: no account")
        ),
        Item(
            symbol: "camera",
            title: NSLocalizedString("Optional permissions", comment: "Privacy statement title"),
            detail: NSLocalizedString("Receipts and locations are optional. Trallet asks for camera or location access only when you use those features, and you can keep recording expenses if you deny them.", comment: "Privacy statement: optional permissions")
        ),
        Item(
            symbol: "wifi.slash",
            title: NSLocalizedString("Works offline", comment: "Privacy statement title"),
            detail: NSLocalizedString("Core expense tracking works offline. Searching for a place uses Apple's Maps service, which needs a network connection; you can always type a place name instead.", comment: "Privacy statement: offline")
        ),
        Item(
            symbol: "square.and.arrow.up",
            title: NSLocalizedString("Exports and sharing", comment: "Privacy statement title"),
            detail: NSLocalizedString("A CSV export includes the selected wallet's full transaction history, amounts, categories, payment methods, notes, and any stored exchange-rate details. Receipt images, locations, and coordinates are not included. Anything you export or share is a copy outside Trallet; resetting Trallet does not delete those copies.", comment: "Privacy statement: exports")
        ),
        Item(
            symbol: "externaldrive.badge.timemachine",
            title: NSLocalizedString("Device backups", comment: "Privacy statement title"),
            detail: NSLocalizedString("Depending on your device settings, iCloud or computer backups may contain Trallet data. Resetting Trallet does not change those backups.", comment: "Privacy statement: backups")
        )
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: AppSpacing.mediumSmall) {
                        Image(systemName: item.symbol)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(AppColors.accent)
                            .frame(width: 28, alignment: .center)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                            Text(item.title)
                                .font(AppTypography.rowButton)
                                .foregroundStyle(AppColors.primaryText)
                            Text(item.detail)
                                .font(AppTypography.supportingValue)
                                .foregroundStyle(AppColors.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(AppSpacing.cardPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(AppSpacing.pageInset)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(AppColors.background, ignoresSafeAreaEdges: .all)
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        PrivacyView()
    }
}
