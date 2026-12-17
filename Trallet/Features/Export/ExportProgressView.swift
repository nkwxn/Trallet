//
//  ExportProgressView.swift
//  Trallet
//
//  Small SwiftUI progress state presented while a CSV is being generated.
//

import SwiftUI

struct ExportProgressView: View {
    let walletName: String

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            ProgressView()
                .controlSize(.large)
                .tint(AppColors.actionFill)
            Text("Preparing CSV…")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(AppColors.primaryText)
            Text("Creating an export of \(walletName). Your transactions stay on this device.")
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ExportProgressView")
    }
}
