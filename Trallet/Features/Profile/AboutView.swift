//
//  AboutView.swift
//  Trallet
//
//  Application information read from the bundle. Version and build numbers are
//  never hardcoded.
//

import SwiftUI

enum AppInfo {
    static var version: String? { bundledString(forKey: "CFBundleShortVersionString") }
    static var build: String? { bundledString(forKey: "CFBundleVersion") }

    /// e.g. `0.1.0 (4)`, or `—` when the bundle carries neither value.
    static var versionDisplay: String {
        switch (version, build) {
        case let (version?, build?) where !version.isEmpty && !build.isEmpty:
            return "\(version) (\(build))"
        case let (version?, _) where !version.isEmpty:
            return version
        case let (_, build?) where !build.isEmpty:
            return build
        default:
            return "—"
        }
    }

    private static func bundledString(forKey key: String) -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.large) {
                VStack(spacing: AppSpacing.medium) {
                    Image("SplashScreenIcon")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
                        .accessibilityHidden(true)
                    Text("Trallet")
                        .font(AppTypography.navigationTitle)
                        .foregroundStyle(AppColors.primaryText)
                    Text("Version \(AppInfo.versionDisplay)")
                        .font(AppTypography.metadata)
                        .foregroundStyle(AppColors.secondaryText)
                        .accessibilityIdentifier("AboutVersionLabel")
                }

                Text("Trallet helps you track travel expenses, manage trip wallets, and understand your spending.")
                    .font(AppTypography.supportingValue)
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    infoRow(title: NSLocalizedString("Version", comment: "About row: app version"), value: AppInfo.version ?? "—")
                    infoRow(title: NSLocalizedString("Build", comment: "About row: build number"), value: AppInfo.build ?? "—")
                }
                .padding(AppSpacing.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
            }
            .padding(AppSpacing.pageInset)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .background(AppColors.background, ignoresSafeAreaEdges: .all)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
            Spacer(minLength: AppSpacing.small)
            Text(value)
                .font(AppTypography.supportingValue)
                .monospacedDigit()
                .foregroundStyle(AppColors.primaryText)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        AboutView()
    }
}
