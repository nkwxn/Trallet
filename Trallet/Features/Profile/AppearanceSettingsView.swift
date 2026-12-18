//
//  AppearanceSettingsView.swift
//  Trallet
//
//  System, Light and Dark appearance preference. The selection is applied
//  immediately through the shared SettingsService.
//

import SwiftUI

struct AppearanceSettingsView: View {
    let onSelect: (AppearancePreference) -> Void
    @State private var selection: AppearancePreference

    init(selected: AppearancePreference, onSelect: @escaping (AppearancePreference) -> Void) {
        self.onSelect = onSelect
        _selection = State(initialValue: selected)
    }

    var body: some View {
        List {
            Section {
                ForEach(AppearancePreference.allCases) { option in
                    Button {
                        selection = option
                        onSelect(option)
                    } label: {
                        HStack(spacing: AppSpacing.mediumSmall) {
                            VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                                Text(option.title)
                                    .font(AppTypography.rowTitle)
                                    .foregroundStyle(AppColors.primaryText)
                                Text(option.detail)
                                    .font(AppTypography.metadata)
                                    .foregroundStyle(AppColors.secondaryText)
                            }
                            Spacer(minLength: AppSpacing.small)
                            if selection == option {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(AppColors.actionFill)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: AppMetrics.minimumTouchTarget)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("AppearanceRow_\(option.rawValue)")
                    .accessibilityAddTraits(selection == option ? [.isButton, .isSelected] : .isButton)
                    .listRowBackground(AppColors.cardBackground)
                }
            } footer: {
                Text("Appearance changes immediately across Trallet. The Home Screen icon and the system launch screen follow your device settings.")
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppColors.background, ignoresSafeAreaEdges: .all)
        .tint(AppColors.actionFill)
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
