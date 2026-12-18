//
//  InsightsView.swift
//  Trallet
//
//  Read-only SwiftUI spending insights hosted by WalletDetailController in the
//  existing UIKit wallet navigation stack. Uses the shared report model and
//  design tokens; never fetches or calculates financial totals itself.
//

import Charts
import SwiftUI

struct InsightsView: View {
    @Bindable var model: InsightsViewModel

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var formatter: MoneyFormatter { MoneyFormatter(locale: .current) }

    var body: some View {
        Group {
            switch model.state {
            case .loading:
                loadingView
            case .failed(let message):
                errorView(message)
            case .loaded(let report, let wallet):
                loadedView(report: report, wallet: wallet)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background.ignoresSafeArea())
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            model.refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refresh()
            }
        }
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: AppSpacing.medium) {
            ProgressView()
            Text("Loading insights…")
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
        }
        .padding(AppSpacing.large)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("InsightsLoading")
    }

    private func errorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("Insights unavailable")
                .font(AppTypography.sectionHeading)
                .foregroundStyle(AppColors.primaryText)
            InlineErrorView(message: message, retryTitle: NSLocalizedString("Retry", comment: "Retry insights load action")) {
                model.refresh()
            }
        }
        .padding(AppSpacing.pageInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier("InsightsError")
    }

    private func loadedView(report: SpendingReport, wallet: WalletSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.sectionGap) {
                overviewCard(report: report)
                if report.hasExpenses {
                    categoryCard(report: report)
                    timeCard(report: report)
                    paymentCard(report: report)
                    homeCard(report: report, wallet: wallet)
                } else {
                    emptyView(wallet: wallet)
                }
            }
            .padding(.horizontal, AppSpacing.pageInset)
            .padding(.vertical, AppSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("InsightsScrollView")
    }

    // MARK: - Overview

    private func overviewCard(report: SpendingReport) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.mediumSmall) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                Text(report.walletName)
                    .font(AppTypography.sectionHeading)
                    .foregroundStyle(AppColors.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: AppSpacing.small)
                if report.isArchived {
                    Text("Archived")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.warningText)
                        .padding(.horizontal, AppSpacing.small)
                        .padding(.vertical, AppSpacing.extraSmall)
                        .background(AppColors.borderSubtle)
                        .clipShape(Capsule())
                        .accessibilityIdentifier("InsightsArchivedBadge")
                }
            }

            Text("Accounting currency: \(report.currency.code)")
                .font(AppTypography.metadata)
                .foregroundStyle(AppColors.secondaryText)

            VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                Text("Total trip expenses")
                    .font(AppTypography.supportingValue)
                    .foregroundStyle(AppColors.secondaryText)
                MoneyLabel(money: report.totalExpenses)
                    .accessibilityIdentifier("InsightsTotalExpenses")
                Text(expenseCountText(report.expenseCount))
                    .font(AppTypography.metadata)
                    .foregroundStyle(AppColors.secondaryText)
            }

            Text("Excludes opening balances and top-ups.")
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
    }

    private func emptyView(wallet: WalletSnapshot) -> some View {
        let hasFunding = wallet.summary.incomeTotal.minorUnits > 0
            || wallet.summary.cashAvailable.minorUnits > 0
        let message = hasFunding
            ? NSLocalizedString("Funding is recorded, but there are no expenses yet. Add an expense to see spending insights.", comment: "Insights empty state with funding")
            : NSLocalizedString("Add an expense to see spending by category, day, and payment method.", comment: "Insights empty state without expenses")
        return EmptyStateView(
            symbol: "chart.bar.xaxis",
            title: NSLocalizedString("No expenses yet", comment: "Insights empty state title"),
            message: message
        )
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityIdentifier("InsightsEmptyState")
    }

    // MARK: - Categories

    private func categoryCard(report: SpendingReport) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            sectionHeading(NSLocalizedString("Spending by category", comment: "Insights section heading"))
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ForEach(Array(report.categories.enumerated()), id: \.offset) { _, row in
                    categoryRow(row)
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
    }

    @ViewBuilder
    private func categoryRow(_ row: SpendingCategoryRow) -> some View {
        let name = displayCategory(row.category)
        let percentageText = row.percentage?.text(locale: .current) ?? ""
        let accessibleLabel = [name, formatter.accessibilityString(from: row.total), percentageText]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")

        VStack(alignment: .leading, spacing: AppSpacing.small) {
            if dynamicTypeSize.isAccessibilitySize {
                HStack(alignment: .top, spacing: AppSpacing.mediumSmall) {
                    CategoryIcon(category: row.category)
                    Text(name)
                        .font(AppTypography.rowTitle)
                        .foregroundStyle(AppColors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                    MoneyLabel(money: row.total, style: AppTypography.amount)
                    Spacer(minLength: AppSpacing.small)
                    Text(percentageText)
                        .font(AppTypography.supportingValue.weight(.semibold))
                        .foregroundStyle(AppColors.secondaryText)
                }
            } else {
                HStack(alignment: .top, spacing: AppSpacing.mediumSmall) {
                    CategoryIcon(category: row.category)
                    VStack(alignment: .leading, spacing: AppSpacing.extraSmall) {
                        Text(name)
                            .font(AppTypography.rowTitle)
                            .foregroundStyle(AppColors.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(percentageText)
                            .font(AppTypography.metadata)
                            .foregroundStyle(AppColors.secondaryText)
                    }
                    Spacer(minLength: AppSpacing.small)
                    MoneyLabel(money: row.total, style: AppTypography.amount)
                }
            }

            InsightsBar(fraction: row.percentage?.fraction ?? 0, tint: AppColors.accent)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibleLabel))
    }

    // MARK: - Time

    private func timeCard(report: SpendingReport) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            sectionHeading(NSLocalizedString("Spending over time", comment: "Insights section heading"))

            if !report.days.isEmpty {
                Text(datedSummary(report))
                    .font(AppTypography.supportingValue)
                    .foregroundStyle(AppColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("InsightsChartSummary")

                Chart(report.days, id: \.day) { row in
                    BarMark(
                        x: .value("Date", row.day, unit: .day),
                        y: .value("Spent", chartValue(for: row.total))
                    )
                    .foregroundStyle(AppColors.accent)
                    .cornerRadius(4)
                    .accessibilityLabel(Text(shortDate(row.day)))
                    .accessibilityValue(Text(formatter.accessibilityString(from: row.total)))
                }
                .chartXAxis {
                    AxisMarks(values: xAxisDates(for: report.days)) { _ in
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(axisAmountText(amount, currency: report.currency))
                            }
                        }
                    }
                }
                .frame(height: 220)
                .accessibilityIdentifier("InsightsChart")
            }

            if report.undatedExpenseCount > 0 {
                undatedDisclosure(report)
            }
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
    }

    private func undatedDisclosure(_ report: SpendingReport) -> some View {
        let totalText = formatter.string(from: report.undatedExpenseTotal)
        let message: String
        if report.undatedExpenseCount == 1 {
            message = String(
                format: NSLocalizedString(
                    "%@ across 1 expense with no recorded date. Included in total expenses, but not shown in the chart.",
                    comment: "Insights undated expenses disclosure, singular"
                ),
                totalText
            )
        } else {
            message = String(
                format: NSLocalizedString(
                    "%@ across %ld expenses with no recorded date. Included in total expenses, but not shown in the chart.",
                    comment: "Insights undated expenses disclosure, plural"
                ),
                totalText,
                report.undatedExpenseCount
            )
        }
        return HStack(alignment: .top, spacing: AppSpacing.small) {
            Image(systemName: "calendar.badge.exclamationmark")
                .foregroundStyle(AppColors.warningText)
                .accessibilityHidden(true)
            Text(message)
                .font(AppTypography.metadata)
                .foregroundStyle(AppColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.mediumSmall)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.background)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("InsightsUndatedDisclosure")
    }

    private func datedSummary(_ report: SpendingReport) -> String {
        guard let first = report.days.first?.day, let last = report.days.last?.day else {
            return ""
        }
        let total = formatter.string(from: report.datedExpenseTotal)
        let dayCount = report.days.count
        if first == last {
            return String(
                format: NSLocalizedString(
                    "Dated expenses total %@ on %@.",
                    comment: "Insights dated summary, single day"
                ),
                total,
                mediumDate(first)
            )
        }
        return String(
            format: NSLocalizedString(
                "Dated expenses total %@ across %ld days, from %@ to %@.",
                comment: "Insights dated summary, multiple days"
            ),
            total,
            dayCount,
            mediumDate(first),
            mediumDate(last)
        )
    }

    /// Limits explicit date-axis marks to roughly five labels while keeping
    /// the first and last spending days visible.
    private func xAxisDates(for days: [SpendingDayRow]) -> [Date] {
        guard !days.isEmpty else { return [] }
        let step = max(1, (days.count + 4) / 5)
        var indices = Array(stride(from: 0, to: days.count, by: step))
        if let last = days.indices.last, indices.last != last {
            indices.append(last)
        }
        return indices.map { days[$0].day }
    }

    // MARK: - Payment methods

    private func paymentCard(report: SpendingReport) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            sectionHeading(NSLocalizedString("Payment methods", comment: "Insights section heading"))
            paymentRow(
                title: NSLocalizedString("Cash", comment: "Insights payment method: cash"),
                symbol: "banknote.fill",
                money: report.cashExpenses,
                percentage: report.cashPercentage,
                tint: AppColors.accent,
                amountIdentifier: "InsightsCashAmount"
            )
            paymentRow(
                title: NSLocalizedString("Card", comment: "Insights payment method: card"),
                symbol: "creditcard.fill",
                money: report.cardExpenses,
                percentage: report.cardPercentage,
                tint: AppColors.primaryText,
                amountIdentifier: "InsightsCardAmount"
            )
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
    }

    private func paymentRow(
        title: String,
        symbol: String,
        money: Money,
        percentage: ReportPercentage?,
        tint: Color,
        amountIdentifier: String
    ) -> some View {
        let percentText = percentage?.text(locale: .current) ?? ""
        return VStack(alignment: .leading, spacing: AppSpacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppTypography.rowTitle)
                    .foregroundStyle(AppColors.primaryText)
                Spacer(minLength: AppSpacing.small)
                MoneyLabel(money: money, style: AppTypography.amount)
                    .accessibilityIdentifier(amountIdentifier)
                Text(percentText)
                    .font(AppTypography.supportingValue.weight(.semibold))
                    .foregroundStyle(AppColors.secondaryText)
                    .frame(minWidth: 48, alignment: .trailing)
            }
            InsightsBar(fraction: percentage?.fraction ?? 0, tint: tint)
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Home currency

    @ViewBuilder
    private func homeCard(report: SpendingReport, wallet: WalletSnapshot) -> some View {
        switch report.homeEquivalent {
        case .complete(let homeCurrency, let total, let convertedCount, let totalCount):
            homeValueCard(
                title: NSLocalizedString("Home currency equivalent", comment: "Insights home currency card title"),
                homeCurrency: homeCurrency,
                money: total,
                note: String(format: NSLocalizedString("%ld of %ld expenses converted using stored exchange rates.", comment: "Insights home equivalent note"), convertedCount, totalCount),
                identifier: "InsightsHomeEquivalentComplete"
            )
        case .partial(let homeCurrency, let subtotal, let convertedCount, let totalCount):
            homeValueCard(
                title: NSLocalizedString("Converted subtotal", comment: "Insights partial home currency card title"),
                homeCurrency: homeCurrency,
                money: subtotal,
                note: String(format: NSLocalizedString("%ld of %ld expenses converted using stored exchange rates. This is not the full trip total.", comment: "Insights partial home equivalent note"), convertedCount, totalCount),
                identifier: "InsightsHomeEquivalentPartial"
            )
        case .unavailable(.mixedHomeCurrencies(let codes)):
            homeUnavailableCard(
                message: String(format: NSLocalizedString("Home currency equivalent is unavailable because stored rates use different home currencies (%@).", comment: "Insights mixed home currencies message"), codes.joined(separator: ", "))
            )
        case .unavailable(.invalidStoredSnapshot):
            homeUnavailableCard(
                message: NSLocalizedString("Home currency equivalent is unavailable because stored exchange-rate data needs attention.", comment: "Insights invalid stored rate message")
            )
        case .unavailable(.conversionOverflow):
            homeUnavailableCard(
                message: NSLocalizedString("Home currency equivalent is unavailable because the converted amount is too large to display safely.", comment: "Insights overflow message")
            )
        case .unavailable(.noStoredRates):
            if wallet.homeCurrency != nil {
                homeUnavailableCard(
                    message: NSLocalizedString("Home currency equivalent is unavailable because no expenses have stored exchange rates.", comment: "Insights no stored rates message")
                )
            }
        case .unavailable(.noExpenses):
            EmptyView()
        }
    }

    private func homeValueCard(
        title: String,
        homeCurrency: CurrencyMetadata,
        money: Money,
        note: String,
        identifier: String
    ) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            sectionHeading(title)
            Text("Home currency: \(homeCurrency.code)")
                .font(AppTypography.metadata)
                .foregroundStyle(AppColors.secondaryText)
            MoneyLabel(money: money)
            Text(note)
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    private func homeUnavailableCard(message: String) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            sectionHeading(NSLocalizedString("Home currency equivalent", comment: "Insights home currency card title"))
            Text(message)
                .font(AppTypography.supportingValue)
                .foregroundStyle(AppColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("InsightsHomeEquivalentUnavailable")
    }

    // MARK: - Formatting and chart-only conversion

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(AppTypography.sectionHeading)
            .foregroundStyle(AppColors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func displayCategory(_ category: String) -> String {
        category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? NSLocalizedString("Uncategorized", comment: "Category fallback for transactions without a category")
            : category
    }

    private func expenseCountText(_ count: Int) -> String {
        if count == 1 {
            return NSLocalizedString("1 expense", comment: "Insights count for a single expense")
        }
        return String(
            format: NSLocalizedString("%ld expenses", comment: "Insights count for multiple expenses"),
            count
        )
    }

    /// Converts an already-exact `Money` value to major units only for Swift
    /// Charts rendering. No financial arithmetic happens in this view.
    private func chartValue(for money: Money) -> Double {
        NSDecimalNumber(decimal: money.majorUnits).doubleValue
    }

    private func axisAmountText(_ value: Double, currency: CurrencyMetadata) -> String {
        let numberFormatter = NumberFormatter()
        numberFormatter.locale = .current
        numberFormatter.numberStyle = .decimal
        numberFormatter.minimumFractionDigits = 0
        numberFormatter.maximumFractionDigits = Int(currency.scale)
        let number = numberFormatter.string(from: NSNumber(value: value)) ?? String(value)
        return "\(currency.code) \(number)"
    }

    private func mediumDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

private struct InsightsBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColors.borderSubtle)
                Capsule()
                    .fill(tint)
                    .frame(width: geometry.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
