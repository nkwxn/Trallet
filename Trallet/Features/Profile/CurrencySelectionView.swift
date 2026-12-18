//
//  CurrencySelectionView.swift
//  Trallet
//
//  Searchable, native currency selection for the default home currency.
//

import SwiftUI

struct CurrencySelectionView: View {
    let onSelect: (String?) -> Void

    @State private var selection: String?
    @State private var searchText = ""
    @Environment(\.dismiss) private var dismiss

    init(selectedCode: String?, onSelect: @escaping (String?) -> Void) {
        self.onSelect = onSelect
        _selection = State(initialValue: selectedCode)
    }

    private var filteredCodes: [String] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return CurrencyCatalog.supportedCodes }
        return CurrencyCatalog.supportedCodes.filter { code in
            guard let metadata = CurrencyMetadata(code: code) else { return false }
            return code.localizedStandardContains(query)
                || metadata.displayName.localizedStandardContains(query)
        }
    }

    var body: some View {
        List {
            Section {
                Button {
                    choose(nil)
                } label: {
                    row(code: nil, name: "No default currency", isSelected: selection == nil)
                }
                .accessibilityIdentifier("CurrencyRow_None")
                .accessibilityAddTraits(selection == nil ? [.isButton, .isSelected] : .isButton)
                .listRowBackground(AppColors.cardBackground)

                ForEach(filteredCodes, id: \.self) { code in
                    let metadata = CurrencyMetadata(code: code)
                    Button {
                        choose(code)
                    } label: {
                        row(code: code, name: metadata?.displayName ?? code, isSelected: selection == code)
                    }
                    .accessibilityIdentifier("CurrencyRow_\(code)")
                    .accessibilityAddTraits(selection == code ? [.isButton, .isSelected] : .isButton)
                    .listRowBackground(AppColors.cardBackground)
                }
            } footer: {
                Text("This default is used for new wallets and currency conversion forms. Existing wallets keep their own currency.")
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppColors.background, ignoresSafeAreaEdges: .all)
        .tint(AppColors.actionFill)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search currencies"
        )
        .navigationTitle("Default Home Currency")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(code: String?, name: String, isSelected: Bool) -> some View {
        HStack(spacing: AppSpacing.mediumSmall) {
            VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                Text(code ?? "Not set")
                    .font(AppTypography.rowTitle.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                Text(name)
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
            }
            Spacer(minLength: AppSpacing.small)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.actionFill)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: AppMetrics.minimumTouchTarget)
        .contentShape(Rectangle())
    }

    private func choose(_ code: String?) {
        selection = code
        onSelect(code)
        dismiss()
    }
}
