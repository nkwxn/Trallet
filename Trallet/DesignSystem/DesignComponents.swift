//
//  DesignComponents.swift
//  Trallet
//
//  Small reusable SwiftUI components built on the shared tokens. The set is
//  intentionally limited to what Phase 2 needs; this is not a custom UI
//  framework.
//

import SwiftUI

// MARK: - MoneyLabel

struct MoneyLabel: View {
    let money: Money
    var includesCurrencyCode: Bool = true
    var style: Font = AppTypography.money

    private var formatter: MoneyFormatter { MoneyFormatter(locale: .current) }

    var body: some View {
        Text(formatter.string(from: money, includesCurrencyCode: includesCurrencyCode))
            .font(style)
            .monospacedDigit()
            .foregroundStyle(AppColors.primaryText)
            .accessibilityLabel(Text(formatter.accessibilityString(from: money)))
    }
}

// MARK: - EmptyStateView

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            Image(systemName: symbol)
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(AppColors.accent)
                .accessibilityHidden(true)
            Text(title)
                .font(AppTypography.sectionHeading)
                .foregroundStyle(AppColors.primaryText)
                .multilineTextAlignment(.center)
            Text(message)
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
                .multilineTextAlignment(.center)
            if let actionTitle = actionTitle, let action = action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryActionButtonStyle())
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - FormSectionHeader

/// Consistent, high-contrast Form section heading that keeps Dynamic Type.
struct FormSectionHeader: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(AppColors.secondaryText)
    }
}

// MARK: - InlineErrorView

struct InlineErrorView: View {
    let message: String
    var retryTitle: String? = nil
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Label {
                Text(message)
                    .font(AppTypography.supportingValue)
                    .foregroundStyle(AppColors.expenseText)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.expenseText)
            }
            if let retryTitle = retryTitle, let retry = retry {
                Button(retryTitle, action: retry)
                    .font(AppTypography.rowButton)
                    .foregroundStyle(AppColors.actionFill)
                    .frame(minHeight: AppMetrics.minimumTouchTarget, alignment: .leading)
            }
        }
        .padding(AppSpacing.medium)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - PrimaryActionButton

struct PrimaryActionButtonStyle: ButtonStyle {
    var isEnabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTypography.rowButton)
            .foregroundStyle(isEnabled ? AppColors.onActionFill : AppColors.primaryText)
            .frame(maxWidth: .infinity, minHeight: AppMetrics.minimumTouchTarget)
            .padding(.horizontal, AppSpacing.medium)
            .background(isEnabled ? AppColors.actionFill : AppColors.borderSubtle)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct PrimaryActionButton: View {
    let title: LocalizedStringKey
    var isSaving: Bool = false
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.small) {
                if isSaving {
                    ProgressView()
                        .controlSize(.small)
                        .tint(isEnabled ? AppColors.onActionFill : AppColors.primaryText)
                        .accessibilityHidden(true)
                }
                Text(isSaving ? "Saving…" : title)
            }
        }
        .buttonStyle(PrimaryActionButtonStyle(isEnabled: isEnabled && !isSaving))
        .disabled(!isEnabled || isSaving)
    }
}

// MARK: - CategoryIcon

struct CategoryIcon: View {
    let category: String
    var size: CGFloat = 22

    private static let symbols: [(String, String)] = [
        ("Food", "fork.knife"),
        ("Shopping", "bag.fill"),
        ("Transport", "tram.fill"),
        ("Accommodation", "bed.double.fill"),
        ("Ticket", "ticket.fill"),
        ("Top up", "arrow.up.circle.fill"),
        ("Opening Balance", "flag.checkered")
    ]

    private var symbolName: String {
        let lowered = category.lowercased()
        if let match = Self.symbols.first(where: { lowered.contains($0.0.lowercased()) }) {
            return match.1
        }
        return "ellipsis.circle"
    }

    private var tint: Color {
        category.localizedCaseInsensitiveContains("Top up") || category.localizedCaseInsensitiveContains("Opening")
            ? AppColors.successText
            : AppColors.accent
    }

    var body: some View {
        Image(systemName: symbolName)
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(tint)
            .accessibilityHidden(true)
    }
}

// MARK: - WalletSummaryCard

struct WalletSummaryCard: View {
    let wallet: WalletSnapshot

    private var formatter: MoneyFormatter { MoneyFormatter(locale: .current) }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            HStack(spacing: AppSpacing.small) {
                Text(wallet.name)
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(AppColors.primaryText)
                Text(wallet.currency.code)
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
                if wallet.isArchived {
                    Text("Archived")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.warningText)
                        .padding(.horizontal, AppSpacing.small)
                        .padding(.vertical, AppSpacing.extraSmall)
                        .background(AppColors.borderSubtle)
                        .clipShape(Capsule())
                }
            }
            MoneyLabel(money: wallet.summary.cashAvailable, style: AppTypography.money)
            LabeledContent("Total spend") {
                Text(formatter.string(from: wallet.summary.totalTripSpend))
                    .monospacedDigit()
                    .foregroundStyle(AppColors.secondaryText)
            }
            if !wallet.summary.cardSpend.isZero {
                LabeledContent("Card spend") {
                    Text(formatter.string(from: wallet.summary.cardSpend))
                        .monospacedDigit()
                        .foregroundStyle(AppColors.secondaryText)
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - TransactionRow

struct TransactionRow: View {
    let transaction: TransactionSnapshot
    var showsReceiptIndicator: Bool = true

    private var formatter: MoneyFormatter { MoneyFormatter(locale: .current) }
    private var isFunding: Bool { transaction.kind.isFunding }

    private var dateText: String {
        guard let date = transaction.date else { return NSLocalizedString("Unknown date", comment: "Legacy transaction date placeholder") }
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return df.string(from: date)
    }

    var body: some View {
        HStack(spacing: AppSpacing.mediumSmall) {
            CategoryIcon(category: transaction.category)
            VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                Text(transaction.category)
                    .font(AppTypography.rowTitle)
                    .foregroundStyle(AppColors.primaryText)
                HStack(spacing: AppSpacing.small) {
                    Text(dateText)
                        .font(AppTypography.metadata)
                        .foregroundStyle(AppColors.secondaryText)
                    if let method = transaction.paymentMethod {
                        Text(method == .card ? "Credit Card" : "Cash")
                            .font(AppTypography.metadata)
                            .foregroundStyle(AppColors.secondaryText)
                    }
                    if showsReceiptIndicator && !transaction.attachmentIDs.isEmpty {
                        Image(systemName: "paperclip")
                            .font(AppTypography.metadata)
                            .foregroundStyle(AppColors.secondaryText)
                            .accessibilityLabel("Has receipt")
                    }
                }
            }
            Spacer(minLength: AppSpacing.small)
            Text(formatter.string(from: transaction.amount))
                .font(AppTypography.amount)
                .monospacedDigit()
                .foregroundStyle(isFunding ? AppColors.successText : AppColors.primaryText)
                .accessibilityLabel(Text((isFunding ? "Funding " : "Expense ") + formatter.accessibilityString(from: transaction.amount)))
        }
        .padding(.vertical, AppSpacing.relatedRow)
        .accessibilityElement(children: .combine)
    }
}
