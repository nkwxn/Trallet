//
//  BudgetView.swift
//  Trallet
//
//  Standalone SwiftUI budget editor hosted from WalletDetailController. Owns
//  its modal navigation stack (Cancel) while Save lives in the form so the
//  primary action stays reachable.
//

import SwiftUI

struct BudgetView: View {
    @Bindable var model: BudgetViewModel
    let onDismiss: () -> Void

    @State private var isConfirmingRemove = false
    @State private var isConfirmingDiscard = false

    private var formatter: MoneyFormatter { MoneyFormatter(locale: .current) }

    var body: some View {
        NavigationStack {
            Form {
                summarySection
                if model.isReadOnly {
                    archivedSection
                } else {
                    amountSection
                    if let preview = model.preview {
                        previewSection(preview)
                    }
                    if let errorMessage = model.errorMessage {
                        errorSection(errorMessage)
                    }
                    actionsSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.background, ignoresSafeAreaEdges: .all)
            .tint(AppColors.actionFill)
            .navigationTitle("Trip Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if model.hasUnsavedChanges {
                            isConfirmingDiscard = true
                        } else {
                            onDismiss()
                        }
                    } label: {
                        Text("Cancel")
                            .font(.body)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)
                    .disabled(model.phase != .editing)
                    .accessibilityIdentifier("BudgetCancelButton")
                }
            }
            .interactiveDismissDisabled(model.hasUnsavedChanges || model.phase != .editing)
            .alert("Discard changes?", isPresented: $isConfirmingDiscard) {
                Button("Keep Editing", role: .cancel) {}
                Button("Discard Changes", role: .destructive) { onDismiss() }
            } message: {
                Text("Your edits to this budget will not be saved.")
            }
        }
    }

    // MARK: - Sections

    private var summarySection: some View {
        Section {
            summaryRow(title: "Name", value: model.wallet.name)
            summaryRow(title: "Currency", value: model.wallet.currency.code)
            summaryRow(
                title: "Total Trip Spending",
                value: formatter.string(from: model.wallet.summary.totalTripSpend)
            )
            if let budget = model.wallet.budget {
                summaryRow(title: "Current Budget", value: formatter.string(from: budget))
            }
        } header: {
            FormSectionHeader(title: "Wallet")
        }
    }

    private func summaryRow(title: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Text(title)
                .font(.body)
                .foregroundStyle(AppColors.primaryText)
            Spacer(minLength: AppSpacing.small)
            Text(value)
                .font(.body)
                .monospacedDigit()
                .foregroundStyle(AppColors.primaryText)
                .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: AppMetrics.minimumTouchTarget)
        .listRowBackground(AppColors.cardBackground)
    }

    private var archivedSection: some View {
        Section {
            Label {
                Text("This wallet is archived. Restore it to change its budget.")
                    .font(AppTypography.supportingValue)
                    .foregroundStyle(AppColors.secondaryText)
            } icon: {
                Image(systemName: "archivebox")
                    .foregroundStyle(AppColors.secondaryText)
            }
            .listRowBackground(AppColors.cardBackground)
        }
    }

    private var amountSection: some View {
        Section {
            HStack(alignment: .center, spacing: AppSpacing.small) {
                Text(model.wallet.currency.code)
                    .font(.headline)
                    .foregroundStyle(AppColors.secondaryText)
                    .accessibilityHidden(true)
                TextField("0", text: $model.draftText)
                    .keyboardType(.decimalPad)
                    .font(AppTypography.money)
                    .monospacedDigit()
                    .foregroundStyle(AppColors.primaryText)
                    .accessibilityLabel(Text("Budget amount in \(model.wallet.currency.code)"))
                    .accessibilityIdentifier("BudgetAmountField")
            }
            .frame(minHeight: AppMetrics.minimumTouchTarget)
            .listRowBackground(AppColors.cardBackground)

            if let message = model.validationMessage {
                Label {
                    Text(message)
                        .font(AppTypography.metadata)
                        .foregroundStyle(AppColors.expenseText)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppColors.expenseText)
                }
                .listRowBackground(AppColors.cardBackground)
            }

            Text(model.hasBudget
                 ? "Edit the budget for this trip in \(model.wallet.currency.code)."
                 : "Enter the total budget for this trip in \(model.wallet.currency.code).")
                .font(AppTypography.metadata)
                .foregroundStyle(AppColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .listRowBackground(AppColors.cardBackground)
        } header: {
            FormSectionHeader(title: "Budget Amount")
        }
    }

    private func previewSection(_ preview: BudgetProgress) -> some View {
        Section {
            BudgetProgressCard(progress: preview)
                .accessibilityIdentifier("BudgetPreviewCard")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } header: {
            FormSectionHeader(title: "Preview")
        }
    }

    private func errorSection(_ message: String) -> some View {
        Section {
            InlineErrorView(message: message)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    private var actionsSection: some View {
        VStack {
            PrimaryActionButton(
                title: model.hasBudget ? "Save Changes" : "Save Budget",
                isSaving: model.phase == .saving,
                isEnabled: model.canSave,
                action: saveBudget
            )
            .accessibilityIdentifier("BudgetSaveButton")

            if model.hasBudget {
                Button(role: .destructive) {
                    isConfirmingRemove = true
                } label: {
                    HStack(spacing: AppSpacing.small) {
                        if model.phase == .removing {
                            ProgressView()
                        }
                        Text(model.phase == .removing ? "Removing…" : "Remove Budget")
                            .font(AppTypography.rowTitle)
                    }
                    .frame(maxWidth: .infinity, minHeight: AppMetrics.minimumTouchTarget)
                }
                .disabled(model.phase != .editing)
                .accessibilityIdentifier("BudgetRemoveButton")
                .alert("Remove this budget?", isPresented: $isConfirmingRemove) {
                    Button("Cancel", role: .cancel) {}
                    Button("Remove Budget", role: .destructive) {
                        if model.removeBudget() { onDismiss() }
                    }
                } message: {
                    Text("The wallet and its transactions are kept. Only the budget is removed.")
                }
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: AppSpacing.medium, leading: 0, bottom: AppSpacing.medium, trailing: 0))
    }

    private func saveBudget() {
        if model.save() { onDismiss() }
    }
}
