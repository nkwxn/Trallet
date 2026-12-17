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
                amountRow(title: "Budget", money: progress.budget)
                amountRow(title: "Spent", money: progress.totalTripSpend)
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
            return "\(progress.percentText()) used · \(formatter.string(from: progress.budgetRemaining)) left"
        case .fullyConsumed:
            return "Budget reached · \(progress.percentText()) used"
        case .exceeded:
            let over = progress.overBudgetAmount.map { formatter.string(from: $0) } ?? ""
            return "\(progress.percentText()) used · \(over) over budget"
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
            summary = "Trip budget, \(budget). Spent \(spent). \(percent) used. \(over) over budget."
        case .onTrack, .fullyConsumed:
            summary = "Trip budget, \(budget). Spent \(spent). \(percent) used. \(formatter.accessibilityString(from: progress.budgetRemaining)) remaining."
        }
        return isArchived ? summary + " Read-only." : summary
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
