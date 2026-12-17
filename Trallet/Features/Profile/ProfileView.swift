//
//  ProfileView.swift
//  Trallet
//
//  Native SwiftUI Profile destination: local display name, default home
//  currency, appearance, data and privacy, and About.
//

import SwiftUI

struct ProfileView: View {
    @Bindable var model: ProfileViewModel

    var body: some View {
        Form {
            profileSection
            preferencesSection
            dataSection
            aboutSection
        }
        .scrollContentBackground(.hidden)
        .background(AppColors.background, ignoresSafeAreaEdges: .all)
        .tint(AppColors.actionFill)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.large)
        .alert(resetOutcomeTitle, isPresented: resetOutcomePresented) {
            Button("OK", role: .cancel) {
                model.dismissResetOutcome()
            }
        } message: {
            Text(resetOutcomeMessage)
        }
    }

    // MARK: - Sections

    private var profileSection: some View {
        Section {
            HStack(spacing: AppSpacing.medium) {
                avatar
                VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                    Text(model.greeting)
                        .font(AppTypography.sectionHeading)
                        .foregroundStyle(AppColors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Your profile stays on this device.")
                        .font(AppTypography.metadata)
                        .foregroundStyle(AppColors.secondaryText)
                }
            }
            .padding(.vertical, AppSpacing.extraSmall)
            .listRowBackground(AppColors.cardBackground)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ProfileHeader")

            HStack(spacing: AppSpacing.small) {
                Text("Display Name")
                    .font(AppTypography.rowTitle)
                    .foregroundStyle(AppColors.primaryText)
                Spacer(minLength: AppSpacing.small)
                TextField("Add your name", text: $model.nameDraft)
                    .font(AppTypography.rowTitle)
                    .foregroundStyle(AppColors.primaryText)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .accessibilityIdentifier("ProfileDisplayNameField")
            }
            .frame(minHeight: AppMetrics.minimumTouchTarget)
            .listRowBackground(AppColors.cardBackground)
        }
    }

    private var preferencesSection: some View {
        Section("Preferences") {
            NavigationLink {
                CurrencySelectionView(selectedCode: model.profile.homeCurrency?.code) { code in
                    model.setHomeCurrency(code)
                }
            } label: {
                LabeledContent("Default Home Currency", value: model.profile.homeCurrency?.code ?? "Not set")
                    .foregroundStyle(AppColors.primaryText)
            }
            .accessibilityIdentifier("ProfileHomeCurrencyRow")
            .listRowBackground(AppColors.cardBackground)

            NavigationLink {
                AppearanceSettingsView(selected: model.profile.appearance) { appearance in
                    model.setAppearance(appearance)
                }
            } label: {
                LabeledContent("Appearance", value: model.profile.appearance.title)
                    .foregroundStyle(AppColors.primaryText)
            }
            .accessibilityIdentifier("ProfileAppearanceRow")
            .listRowBackground(AppColors.cardBackground)
        }
    }

    private var dataSection: some View {
        Section {
            NavigationLink {
                PrivacyView()
            } label: {
                Label("How Your Data Is Stored", systemImage: "lock.shield")
                    .foregroundStyle(AppColors.primaryText)
            }
            .accessibilityIdentifier("ProfilePrivacyRow")
            .listRowBackground(AppColors.cardBackground)

            Button(role: .destructive) {
                model.isConfirmingReset = true
            } label: {
                HStack(spacing: AppSpacing.small) {
                    if model.isResetting {
                        ProgressView()
                    }
                    Text(model.isResetting ? "Resetting…" : "Reset All Data")
                        .font(AppTypography.rowTitle)
                }
                .frame(minHeight: AppMetrics.minimumTouchTarget, alignment: .leading)
            }
            .disabled(model.isResetting)
            .accessibilityIdentifier("ProfileResetAllDataRow")
            .listRowBackground(AppColors.cardBackground)
            .alert("Reset all Trallet data?", isPresented: $model.isConfirmingReset) {
                Button("Cancel", role: .cancel) {}
                Button("Reset All Data", role: .destructive) {
                    model.confirmReset()
                }
            } message: {
                Text("This permanently removes your wallets, transactions, budgets, receipts, saved locations, and local preferences from Trallet. Files previously exported or stored in device backups are unaffected.")
            }
        } header: {
            Text("Data and Privacy")
        } footer: {
            Text("Your wallets and transactions are stored only on this device.")
        }
    }

    private var aboutSection: some View {
        Section("About") {
            NavigationLink {
                AboutView()
            } label: {
                HStack {
                    Label("About Trallet", systemImage: "info.circle")
                        .foregroundStyle(AppColors.primaryText)
                    Spacer(minLength: AppSpacing.small)
                    Text(AppInfo.versionDisplay)
                        .font(AppTypography.metadata)
                        .foregroundStyle(AppColors.secondaryText)
                }
            }
            .accessibilityIdentifier("ProfileAboutRow")
            .listRowBackground(AppColors.cardBackground)
        }
    }

    // MARK: - Avatar

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(AppColors.actionFill)
                .frame(width: 56, height: 56)
            if let initials = model.initials {
                Text(initials)
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(AppColors.onActionFill)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            } else {
                Image(systemName: "person.fill")
                    .font(.title2)
                    .foregroundStyle(AppColors.onActionFill)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Reset outcome alert

    private var resetOutcomeTitle: LocalizedStringKey {
        switch model.resetState {
        case .failed:
            return "Couldn't reset Trallet data"
        case .completedWithWarnings:
            return "Data removed, cleanup unfinished"
        case .idle, .resetting:
            return ""
        }
    }

    private var resetOutcomeMessage: String {
        switch model.resetState {
        case .failed(let message):
            return message
        case .completedWithWarnings(let count):
            let noun = count == 1 ? "file" : "files"
            return "Your wallets, transactions and preferences were removed, but \(count) leftover \(noun) couldn't be deleted. Run Reset All Data again to finish."
        case .idle, .resetting:
            return ""
        }
    }

    private var resetOutcomePresented: Binding<Bool> {
        Binding(
            get: {
                switch model.resetState {
                case .failed, .completedWithWarnings:
                    return true
                case .idle, .resetting:
                    return false
                }
            },
            set: { isPresented in
                if !isPresented {
                    model.dismissResetOutcome()
                }
            }
        )
    }
}
