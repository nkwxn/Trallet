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
            title: "Stored on this device",
            detail: "Your wallets, transactions, budgets, receipts and saved places are stored on this device inside Trallet."
        ),
        Item(
            symbol: "person.crop.circle.badge.checkmark",
            title: "No account needed",
            detail: "You don't need an account, and Trallet has no analytics, tracking or advertising."
        ),
        Item(
            symbol: "camera",
            title: "Optional permissions",
            detail: "Receipts and locations are optional. Trallet asks for camera or location access only when you use those features, and you can keep recording expenses if you deny them."
        ),
        Item(
            symbol: "wifi.slash",
            title: "Works offline",
            detail: "Core expense tracking works offline. Searching for a place uses Apple's Maps service, which needs a network connection; you can always type a place name instead."
        ),
        Item(
            symbol: "square.and.arrow.up",
            title: "Exports and sharing",
            detail: "A CSV export includes the selected wallet's full transaction history, amounts, categories, payment methods, notes, and any stored exchange-rate details. Receipt images, locations, and coordinates are not included. Anything you export or share is a copy outside Trallet; resetting Trallet does not delete those copies."
        ),
        Item(
            symbol: "externaldrive.badge.timemachine",
            title: "Device backups",
            detail: "Depending on your device settings, iCloud or computer backups may contain Trallet data. Resetting Trallet does not change those backups."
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
