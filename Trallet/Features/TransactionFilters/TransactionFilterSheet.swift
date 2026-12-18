//
//  TransactionFilterSheet.swift
//  Trallet
//
//  Standalone SwiftUI filter sheet hosted from the existing UIKit wallet detail
//  navigation owner. The draft filter state is local; nothing is applied until
//  the user confirms, and cancelling preserves the previously applied filters.
//

import SwiftUI

struct TransactionFilterSheet: View {
    let currency: CurrencyMetadata
    let categories: [String]
    let initialQuery: TransactionQuery
    let onApply: (TransactionQuery) -> Void
    let onCancel: () -> Void

    @State private var draft: TransactionQuery
    @State private var usesDateRange: Bool

    init(
        currency: CurrencyMetadata,
        categories: [String],
        initialQuery: TransactionQuery,
        onApply: @escaping (TransactionQuery) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.currency = currency
        self.categories = categories
        self.initialQuery = initialQuery
        self.onApply = onApply
        self.onCancel = onCancel
        self._draft = State(initialValue: initialQuery)
        self._usesDateRange = State(initialValue: initialQuery.startDate != nil || initialQuery.endDate != nil)
    }

    private var expenseKinds: Set<TransactionKind> { [.cashExpense, .cardExpense] }
    private var fundingKinds: Set<TransactionKind> { [.topUp, .openingBalance] }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Expenses", isOn: binding(contains: expenseKinds))
                        .listRowBackground(AppColors.cardBackground)
                    Toggle("Top-ups", isOn: binding(contains: [.topUp]))
                        .listRowBackground(AppColors.cardBackground)
                    Toggle("Opening balance", isOn: binding(contains: [.openingBalance]))
                        .listRowBackground(AppColors.cardBackground)
                } header: {
                    FormSectionHeader(title: "Transaction Type")
                }

                Section {
                    ForEach(categories, id: \.self) { category in
                        Toggle(category, isOn: bindingCategories([category]))
                            .listRowBackground(AppColors.cardBackground)
                    }
                } header: {
                    FormSectionHeader(title: "Category")
                }

                Section {
                    Toggle("Cash", isOn: bindingMethods([.cash]))
                        .listRowBackground(AppColors.cardBackground)
                    Toggle("Credit Card", isOn: bindingMethods([.card]))
                        .listRowBackground(AppColors.cardBackground)
                } header: {
                    FormSectionHeader(title: "Payment Method")
                }

                Section {
                    Toggle("Use date range", isOn: $usesDateRange)
                        .listRowBackground(AppColors.cardBackground)
                    if usesDateRange {
                        DatePicker(
                            "Start",
                            selection: Binding(
                                get: { draft.startDate ?? Calendar.current.startOfDay(for: Date()) },
                                set: { draft.startDate = Calendar.current.startOfDay(for: $0) }
                            ),
                            displayedComponents: .date
                        )
                        .listRowBackground(AppColors.cardBackground)
                        DatePicker(
                            "End",
                            selection: Binding(
                                get: { draft.endDate ?? Calendar.current.startOfDay(for: Date()) },
                                set: { draft.endDate = Calendar.current.startOfDay(for: $0) }
                            ),
                            displayedComponents: .date
                        )
                        .listRowBackground(AppColors.cardBackground)
                    }
                } header: {
                    FormSectionHeader(title: "Date Range")
                }

                Section {
                    Button("Reset Filters") {
                        draft = TransactionQuery(searchText: draft.searchText)
                        usesDateRange = false
                    }
                    .foregroundStyle(AppColors.primaryText)
                    .listRowBackground(AppColors.cardBackground)
                }
            }
            // Use the brand BackgroundColor (light warm / dark green) instead
            // of the system grouped background, with card-colored rows.
            .scrollContentBackground(.hidden)
            .background(AppColors.background, ignoresSafeAreaEdges: .all)
            .tint(AppColors.actionFill)
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppColors.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { onCancel() } label: {
                        Text("Cancel")
                            .font(.body)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        var applied = draft
                        if usesDateRange {
                            // The pickers display today until edited, so apply
                            // that bound instead of leaving the range empty.
                            let today = Calendar.current.startOfDay(for: Date())
                            let start = applied.startDate ?? today
                            let end = applied.endDate ?? today
                            if end < start {
                                applied.startDate = end
                                applied.endDate = start
                            } else {
                                applied.startDate = start
                                applied.endDate = end
                            }
                        } else {
                            applied.startDate = nil
                            applied.endDate = nil
                        }
                        onApply(applied)
                    } label: {
                        Text("Apply")
                            .font(.body)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .tint(AppColors.actionFill)
    }

    // MARK: - Toggle bindings

    private func binding(contains: Set<TransactionKind>) -> Binding<Bool> {
        Binding(
            get: { !draft.kinds.isDisjoint(with: contains) },
            set: { isOn in
                if isOn {
                    draft.kinds.formUnion(contains)
                } else {
                    draft.kinds.subtract(contains)
                }
            }
        )
    }

    private func bindingCategories(_ containsCategories: [String]) -> Binding<Bool> {
        Binding(
            get: { containsCategories.allSatisfy { draft.categories.contains($0) } },
            set: { isOn in
                for category in containsCategories {
                    if isOn { draft.categories.insert(category) } else { draft.categories.remove(category) }
                }
            }
        )
    }

    private func bindingMethods(_ methods: Set<PaymentMethod>) -> Binding<Bool> {
        Binding(
            get: { !draft.paymentMethods.isDisjoint(with: methods) },
            set: { isOn in
                if isOn { draft.paymentMethods.formUnion(methods) } else { draft.paymentMethods.subtract(methods) }
            }
        )
    }
}
