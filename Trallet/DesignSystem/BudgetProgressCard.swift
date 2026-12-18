//
//  BudgetProgressCard.swift
//  Trallet
//
//  Read-only budget presentation built on the shared design tokens. Receives a
//  BudgetProgress value derived from the authoritative ledger summary and never
//  fetches or calculates financial data itself.
//

import SwiftUI

struct BudgetProgressCard: View {
    let progress: BudgetProgress
    var isArchived: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var formatter: MoneyFormatter { MoneyFormatter(locale: .current) }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.mediumSmall) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                Text("Trip Budget")
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(AppColors.primaryText)
                Spacer(minLength: AppSpacing.small)
                if isArchived {
                    Text("Read-only")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.secondaryText)
                }
            }

            VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                amountRow(title: NSLocalizedString("Budget", comment: "Budget card budget row"), money: progress.budget)
                amountRow(title: NSLocalizedString("Spent", comment: "Budget card spent row"), money: progress.totalTripSpend)
            }

            ProgressView(value: progress.visualProgress, total: 1)
                .progressViewStyle(.linear)
                .tint(tint)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: progress.visualProgress)
                .accessibilityHidden(true)

            Text(statusText)
                .font(AppTypography.metadata.weight(.semibold))
                .foregroundStyle(statusTint)
                .fixedSize(horizontal: false, vertical: true)

            if isArchived {
                Text("Archived wallets are read-only.")
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
            }
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityIdentifier("BudgetProgressCard")
    }

    // MARK: - Rows

    private func amountRow(title: String, money: Money) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Text(title)
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
            Spacer(minLength: AppSpacing.small)
            Text(formatter.string(from: money))
                .font(AppTypography.supportingValue.monospacedDigit())
                .foregroundStyle(AppColors.primaryText)
        }
    }

    // MARK: - Status

    private var tint: Color {
        switch progress.status {
        case .onTrack: return AppColors.actionFill
        case .fullyConsumed: return AppColors.warningText
        case .exceeded: return AppColors.expenseText
        }
    }

    private var statusTint: Color {
        switch progress.status {
        case .onTrack: return AppColors.primaryText
        case .fullyConsumed: return AppColors.warningText
        case .exceeded: return AppColors.expenseText
        }
    }

    private var statusText: String {
        switch progress.status {
        case .onTrack:
            return String(format: NSLocalizedString("%@ used · %@ left", comment: "Budget status: remaining"), progress.percentText(), formatter.string(from: progress.budgetRemaining))
        case .fullyConsumed:
            return String(format: NSLocalizedString("Budget reached · %@ used", comment: "Budget status: fully consumed"), progress.percentText())
        case .exceeded:
            let over = progress.overBudgetAmount.map { formatter.string(from: $0) } ?? ""
            return String(format: NSLocalizedString("%@ used · %@ over budget", comment: "Budget status: exceeded"), progress.percentText(), over)
        }
    }

    private var accessibilityText: String {
        let budget = formatter.accessibilityString(from: progress.budget)
        let spent = formatter.accessibilityString(from: progress.totalTripSpend)
        let percent = progress.spokenPercentText()
        let summary: String
        switch progress.status {
        case .exceeded:
            let over = progress.overBudgetAmount.map { formatter.accessibilityString(from: $0) } ?? ""
            summary = String(format: NSLocalizedString("Trip budget, %@. Spent %@. %@ used. %@ over budget.", comment: "Budget accessibility summary: exceeded"), budget, spent, percent, over)
        case .onTrack, .fullyConsumed:
            summary = String(format: NSLocalizedString("Trip budget, %@. Spent %@. %@ used. %@ remaining.", comment: "Budget accessibility summary: remaining"), budget, spent, percent, formatter.accessibilityString(from: progress.budgetRemaining))
        }
        return isArchived ? summary + NSLocalizedString(" Read-only.", comment: "Budget accessibility summary: archived suffix") : summary
    }
}

/// Concise prompt shown when a wallet has no budget configured.
struct SetBudgetCard: View {
    var isArchived: Bool = false

    var body: some View {
        HStack(spacing: AppSpacing.mediumSmall) {
            Image(systemName: "target")
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                Text(isArchived ? "No trip budget" : "Set a trip budget")
                    .font(AppTypography.rowButton)
                    .foregroundStyle(AppColors.primaryText)
                Text(isArchived ? "Restore this wallet to set a budget." : "Track spending against a budget for this trip.")
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: AppSpacing.small)
            if !isArchived {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.secondaryText)
                    .accessibilityHidden(true)
            }
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, minHeight: AppMetrics.minimumTouchTarget, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isArchived ? [] : .isButton)
        .accessibilityIdentifier("SetBudgetCard")
    }
}

#Preview {
    VStack(spacing: AppSpacing.medium) {
        SetBudgetCard()
    }
    .padding(AppSpacing.pageInset)
    .background(AppColors.background)
}
