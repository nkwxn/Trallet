//
//  WalletDetailController.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit
import SwiftUI

class WalletDetailController: UITableViewController {
    var cdHelper: CoreDataHelper!
    var settings: SettingsService?
    var exportService: ExportService?

    private static let budgetCellIdentifier = "BudgetSummaryRow"
    var cdWallet: Wallet! {
        didSet {
            if cdWallet.archivedAt != nil {
                self.navigationItem.title = String(format: NSLocalizedString("%@ (Archived)", comment: "Wallet name with archived suffix"), cdWallet.walletName ?? "")
            } else {
                self.navigationItem.title = cdWallet.walletName
            }
        }
    }

    // Applied in-wallet query. Search text and filters combine here; wallet
    // financial summaries are never derived from it.
    private var activeQuery = TransactionQuery()
    private weak var filterButton: UIButton?
    private weak var systemFilterButton: UIButton?

    private let searchController = UISearchController(searchResultsController: nil)
    private var editItem: UIBarButtonItem?
    private var optionsItem: UIBarButtonItem?
    private var exportCoordinator: ExportCoordinator?
    private var floatingAddButton: FloatingAddButton?
    private var sortOrder: TransactionSortOrder = .newestFirst
    private var lastHistoryTitleWidth: CGFloat = 0

    private var isArchived: Bool { cdWallet.archivedAt != nil }
    private var cachedSections: [[Transaction]] = []
    private var cachedHeaders: [Date?] = []
    private var sections: [[Transaction]] { cachedSections }
    private var headers: [Date?] { cachedHeaders }
    private var showsEmptyResults: Bool { activeQuery.hasActiveFilters && cachedSections.isEmpty }

    /// Recomputes the grouped transactions once per query/order/data change.
    /// Data-source callbacks read the cache instead of re-aggregating on every
    /// table access, which kept large wallets off the main thread for seconds.
    private func refreshSectionsFromStore() {
        let snapshot = cdHelper.transactionSectionSnapshot(for: cdWallet, query: activeQuery, sortOrder: sortOrder)
        cachedSections = snapshot.sections
        cachedHeaders = snapshot.headers
    }

    // MARK: - Filter hit target

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateVisibleHistoryTitleCellsIfNeeded()
        guard view.window != nil else { return }
        let searchBar = searchController.searchBar
        guard let systemButton = findSystemFilterButton(in: searchBar) else { return }
        systemFilterButton = systemButton

        let hitButton: UIButton
        if let existing = filterButton {
            hitButton = existing
        } else {
            let button = UIButton(type: .custom)
            button.backgroundColor = .clear
            button.accessibilityIdentifier = "filter"
            button.accessibilityLabel = NSLocalizedString(
                "Filter transactions",
                comment: "Open transaction filters"
            )
            button.addTarget(self, action: #selector(presentFilters), for: .touchUpInside)
            searchBar.addSubview(button)
            filterButton = button
            hitButton = button
        }
        if hitButton.superview !== searchBar {
            searchBar.addSubview(hitButton)
        }
        searchBar.bringSubviewToFront(hitButton)

        let iconRect = systemButton.convert(systemButton.bounds, to: searchBar)
        var hitFrame = CGRect(
            x: iconRect.midX - 22,
            y: iconRect.midY - 22,
            width: 44,
            height: 44
        )
        hitFrame.origin.x = min(max(0, hitFrame.origin.x), max(0, searchBar.bounds.width - 44))
        hitFrame.origin.y = min(max(0, hitFrame.origin.y), max(0, searchBar.bounds.height - 44))
        if hitButton.frame != hitFrame {
            hitButton.frame = hitFrame
        }
        // The native bookmark control is only 19×22 pt; expose the 44 pt
        // overlay as the accessible button and hide the system control from
        // assistive technologies so VoiceOver and audit see one target.
        systemButton.accessibilityElementsHidden = true
        systemButton.isAccessibilityElement = false
    }

    private func findSystemFilterButton(in view: UIView) -> UIButton? {
        if let button = view as? UIButton,
           button !== filterButton,
           button.accessibilityLabel?.lowercased() == "filter" {
            return button
        }
        for subview in view.subviews {
            if let found = findSystemFilterButton(in: subview) {
                return found
            }
        }
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.accessibilityIdentifier = "TransactionHistory"
        // Positive estimated height keeps automatic row heights lazy for
        // 1,000-row wallets; -1 (.automaticDimension) measured every row up
        // front and blocked the main thread for seconds on device.
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 96
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest-benchmark-hide-table-ax") {
            // XCUITest snapshots a 1,000-row table too slowly for device
            // measurements. Rendering/scrolling are unchanged; only the
            // accessibility exposure of the large table is suppressed for the
            // benchmark run so gestures can execute.
            tableView.accessibilityElementsHidden = true
        }
        #endif
        configureNavigationItems()
        configureSearch()
        configureFloatingAddButton()
        registerViewsToTableView()
        refreshSectionsFromStore()
    }

    private func registerViewsToTableView() {
        tableView.register(UINib(nibName: "TransactionHistoryCell", bundle: nil), forCellReuseIdentifier: TransactionHistoryCell.ReuseID())
        tableView.register(UINib(nibName: "TransactionHistoryHeader", bundle: nil), forHeaderFooterViewReuseIdentifier: TransactionHistoryHeader.ReuseID())
        tableView.register(UINib(nibName: "TransactionFooter", bundle: nil), forHeaderFooterViewReuseIdentifier: TransactionHistoryFooter.ReuseID())
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "EmptyResultCell")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.budgetCellIdentifier)
    }

    // MARK: - Navigation items

    private func configureNavigationItems() {
        if let exportService = exportService {
            let coordinator = ExportCoordinator(exporter: exportService)
            coordinator.onExportStateChanged = { [weak self] in
                self?.updateWalletOptionsMenu()
            }
            exportCoordinator = coordinator
        }
        let existing = navigationItem.rightBarButtonItems ?? []
        editItem = existing.last
        editItem?.accessibilityIdentifier = "EditWalletButton"
        rebuildNavigationItems()
    }

    /// Floating Add Transaction control pinned to the bottom-trailing corner
    /// above the safe area, replacing the navigation-bar plus button.
    private func configureFloatingAddButton() {
        let addButton = FloatingAddButton()
        addButton.onTap = { [weak self] in
            self?.performSegue(withIdentifier: "OpenNewTrasaction", sender: nil)
        }
        floatingAddButton = addButton
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        attachFloatingAddButton()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        floatingAddButton?.removeFromSuperview()
    }

    /// Hosts the floating control on the navigation controller's view so it
    /// floats above the table content instead of inside the scroll view.
    private func attachFloatingAddButton() {
        guard let addButton = floatingAddButton,
              let host = navigationController?.view ?? view else { return }
        if addButton.superview !== host {
            addButton.removeFromSuperview()
            host.addSubview(addButton)
            NSLayoutConstraint.activate([
                addButton.trailingAnchor.constraint(
                    equalTo: host.safeAreaLayoutGuide.trailingAnchor,
                    constant: -FloatingAddButton.edgeInset
                ),
                addButton.bottomAnchor.constraint(
                    equalTo: host.safeAreaLayoutGuide.bottomAnchor,
                    constant: -FloatingAddButton.edgeInset
                ),
                addButton.widthAnchor.constraint(equalToConstant: FloatingAddButton.diameter),
                addButton.heightAnchor.constraint(equalToConstant: FloatingAddButton.diameter)
            ])
        }
        addButton.isHidden = isArchived
        host.bringSubviewToFront(addButton)
    }

    private func rebuildNavigationItems() {
        var items: [UIBarButtonItem] = []
        if let editItem = editItem {
            editItem.image = UIImage(systemName: "slider.horizontal.3")
            editItem.title = NSLocalizedString("Edit", comment: "Edit wallet action")
            editItem.isEnabled = !isArchived
            items.append(editItem)
        }

        let options: UIBarButtonItem
        if let existingOptions = optionsItem {
            existingOptions.menu = makeWalletOptionsMenu()
            options = existingOptions
        } else {
            let item = UIBarButtonItem(
                image: UIImage(systemName: "ellipsis.circle"),
                menu: makeWalletOptionsMenu()
            )
            item.accessibilityIdentifier = "WalletOptionsButton"
            item.accessibilityLabel = NSLocalizedString("Wallet options", comment: "Wallet options menu accessibility label")
            optionsItem = item
            options = item
        }
        items.append(options)

        navigationItem.rightBarButtonItems = items
        navigationItem.title = isArchived
            ? String(format: NSLocalizedString("%@ (Archived)", comment: "Wallet name with archived suffix"), cdWallet.walletName ?? "")
            : cdWallet.walletName ?? ""
        floatingAddButton?.isHidden = isArchived
        updateFilterBookmark()
    }

    /// The filter sits in the search field's trailing slot and reflects
    /// whether any non-search filter is active.
    private func updateFilterBookmark() {
        let imageName = activeQuery.hasActiveFilterDimensions
            ? "line.3.horizontal.decrease.circle.fill"
            : "line.3.horizontal.decrease.circle"
        searchController.searchBar.setImage(UIImage(systemName: imageName), for: .bookmark, state: .normal)
    }

    // MARK: - Search

    private func configureSearch() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.delegate = self
        searchController.searchBar.placeholder = NSLocalizedString("Search category or notes", comment: "Transaction search field placeholder")
        searchController.searchBar.accessibilityIdentifier = "TransactionSearchField"

        // The filter lives in the search bar's bookmark slot, directly beside
        // the search field instead of in the navigation bar.
        searchController.searchBar.showsBookmarkButton = true
        searchController.searchBar.setImage(
            UIImage(systemName: "line.3.horizontal.decrease.circle"),
            for: .bookmark,
            state: .normal
        )

        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    func updateSearchResults(for searchController: UISearchController) {
        let text = searchController.searchBar.text ?? ""
        guard text != activeQuery.searchText else { return }
        activeQuery.searchText = text
        refreshSectionsFromStore()
        tableView.reloadData()
    }

    // MARK: - Filters

    func searchBarBookmarkButtonClicked(_ searchBar: UISearchBar) {
        presentFilters()
    }

    @objc private func presentFilters() {
        guard let currency = cdWallet.walletBaseCurrency.flatMap(CurrencyMetadata.init) else { return }
        let categories = Array(
            Set(cdHelper.readAllTransactions(for: cdWallet, query: .all).flatMap { $0.compactMap { $0.transCategory } })
        ).filter { !$0.isEmpty }.sorted()

        let sheet = TransactionFilterSheet(
            currency: currency,
            categories: categories,
            initialQuery: activeQuery,
            onApply: { [weak self] query in
                self?.applyFilter(query)
                self?.dismiss(animated: true)
            },
            onCancel: { [weak self] in
                self?.dismiss(animated: true)
            }
        )
        let controller = UIHostingController(rootView: sheet)
        present(controller, animated: true)
    }

    private func applyFilter(_ query: TransactionQuery) {
        activeQuery = query
        updateFilterBookmark()
        refreshSectionsFromStore()
        tableView.reloadData()
    }

    // MARK: - Sort

    private func makeSortMenu() -> UIMenu {
        let newest = UIAction(
            title: TransactionSortOrder.newestFirst.title,
            state: sortOrder == .newestFirst ? .on : .off
        ) { [weak self] _ in
            self?.setSort(.newestFirst)
        }
        let oldest = UIAction(
            title: TransactionSortOrder.oldestFirst.title,
            state: sortOrder == .oldestFirst ? .on : .off
        ) { [weak self] _ in
            self?.setSort(.oldestFirst)
        }
        return UIMenu(title: NSLocalizedString("Sort Transactions", comment: "Sort menu title"), children: [newest, oldest])
    }

    private func setSort(_ order: TransactionSortOrder) {
        guard order != sortOrder else { return }
        sortOrder = order
        refreshSectionsFromStore()
        tableView.reloadData()
    }

    /// Adds the sort menu button to the trailing edge of the "Transaction
    /// History" title row, next to the title itself.
    private func configureHistoryTitleCell(_ cell: UITableViewCell) {
        let button: UIButton
        if let existing = cell.accessoryView as? UIButton {
            button = existing
        } else {
            button = UIButton(type: .system)
            button.setImage(UIImage(systemName: "arrow.up.arrow.down"), for: .normal)
            button.showsMenuAsPrimaryAction = true
            button.accessibilityLabel = NSLocalizedString("Sort transactions", comment: "Sort transactions accessibility label")
            button.accessibilityIdentifier = "SortTransactionsButton"
            button.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
            cell.accessoryView = button
        }
        button.menu = makeSortMenu()
        cell.accessibilityIdentifier = "TransactionHistoryTitle"
        updateHistoryTitleLabelLayout(in: cell)
    }

    private func updateHistoryTitleLabelLayout(in cell: UITableViewCell) {
        let baseWidth = tableView.bounds.width > 0 ? tableView.bounds.width : cell.contentView.bounds.width
        let availableWidth = max(0, baseWidth - 20 - 56)
        guard let label = cell.contentView.subviews.compactMap({ $0 as? UILabel }).first,
              availableWidth > 0 else { return }
        if label.frame.width != availableWidth {
            label.frame.size.width = availableWidth
        }
    }

    private func updateVisibleHistoryTitleCellsIfNeeded() {
        let width = tableView.bounds.width
        guard width > 0, abs(width - lastHistoryTitleWidth) > 0.5 else { return }
        lastHistoryTitleWidth = width
        for cell in tableView.visibleCells where cell.accessibilityIdentifier == "TransactionHistoryTitle" {
            updateHistoryTitleLabelLayout(in: cell)
        }
    }

    // MARK: - Budget summary and editor

    /// Read-only budget summary hosted from the authoritative wallet snapshot.
    /// Rebuilt on every table reload, so transaction, archive and editor
    /// changes are reflected without a separate cache.
    private func budgetSummaryCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.budgetCellIdentifier, for: indexPath)
        cell.backgroundColor = .clear
        cell.selectionStyle = isArchived ? .none : .default
        cell.accessibilityIdentifier = Self.budgetCellIdentifier

        let snapshot = cdHelper.walletSnapshot(cdWallet)
        let archived = isArchived
        if let snapshot = snapshot,
           let budget = snapshot.budget,
           let progress = BudgetProgress(budget: budget, summary: snapshot.summary) {
            cell.contentConfiguration = UIHostingConfiguration {
                BudgetProgressCard(progress: progress, isArchived: archived)
            }
            .margins(.horizontal, AppSpacing.pageInset)
            .margins(.vertical, AppSpacing.small)
        } else {
            cell.contentConfiguration = UIHostingConfiguration {
                SetBudgetCard(isArchived: archived)
            }
            .margins(.horizontal, AppSpacing.pageInset)
            .margins(.vertical, AppSpacing.small)
        }
        return cell
    }

    private func presentBudgetEditor() {
        guard let snapshot = cdHelper.walletSnapshot(cdWallet), !snapshot.isArchived else { return }
        let repository = cdHelper.ledgerRepository
        let walletID = snapshot.id
        let model = BudgetViewModel(
            wallet: snapshot,
            walletRepository: repository,
            ledgerProvider: { try repository.ledger(forWallet: walletID) }
        )
        var hosting: UIHostingController<BudgetView>?
        let view = BudgetView(model: model) { [weak self] in
            hosting?.dismiss(animated: true) {
                self?.reloadTable()
            }
        }
        let controller = UIHostingController(rootView: view)
        hosting = controller
        present(controller, animated: true) { [weak self, weak controller] in
            controller?.presentationController?.delegate = self
        }
    }

    // MARK: - Insights, export, and Archive in one options menu

    private func makeWalletOptionsMenu() -> UIMenu {
        // Insights
        let insights = UIAction(
            title: NSLocalizedString("Insights", comment: "Wallet insights menu action"),
            image: UIImage(systemName: "chart.bar")
        ) { [weak self] _ in
            self?.presentInsights()
        }
        
        // Export
        let exportDisabled = exportCoordinator == nil || exportCoordinator?.isExporting == true
        let exportAttributes: UIMenuElement.Attributes = exportDisabled ? [.disabled] : []
        let export = UIAction(
            title: NSLocalizedString("Export CSV", comment: "Export wallet CSV menu action"),
            image: UIImage(systemName: "square.and.arrow.up"),
            attributes: exportAttributes
        ) { [weak self] _ in
            self?.requestExport()
        }
        
        // Archive
        let archiveTitle = isArchived
        ? NSLocalizedString("Restore wallet", comment: "Restore archived wallet accessibility label")
        : NSLocalizedString("Archive wallet", comment: "Archive wallet accessibility label")
        let archiveImage = UIImage(systemName: isArchived ? "arrow.uturn.backward.circle" : "archivebox")
        
        let archive = UIAction(
            title: archiveTitle,
            image: archiveImage
        ) { [weak self] _ in
            self?.toggleArchive()
        }
        
        archive.accessibilityIdentifier = "WalletArchiveButton"
        archive.accessibilityLabel = isArchived
            ? NSLocalizedString("Restore wallet", comment: "Restore archived wallet accessibility label")
            : NSLocalizedString("Archive wallet", comment: "Archive wallet accessibility label")
        
        return UIMenu(title: NSLocalizedString("Wallet options", comment: "Wallet options menu title"), children: [insights, export, archive])
    }

    private func updateWalletOptionsMenu() {
        optionsItem?.menu = makeWalletOptionsMenu()
    }

    private func presentInsights() {
        guard let snapshot = cdHelper.walletSnapshot(cdWallet) else {
            presentFeatureFailure(
                title: NSLocalizedString("Unable to open insights", comment: "Insights failure alert title"),
                message: NSLocalizedString("The wallet's financial data couldn't be read. Nothing was changed.", comment: "Insights failure alert message")
            )
            return
        }
        guard let navigationController = navigationController else { return }
        let repository = cdHelper.ledgerRepository
        let walletID = snapshot.id
        let model = InsightsViewModel(
            walletID: walletID,
            walletProvider: { try repository.wallet(id: walletID) },
            ledgerProvider: { try repository.ledger(forWallet: walletID) }
        )
        let controller = InsightsHostingController(rootView: InsightsView(model: model))
        controller.navigationItem.title = NSLocalizedString("Insights", comment: "Insights navigation title")
        controller.navigationItem.largeTitleDisplayMode = .always
        navigationController.pushViewController(controller, animated: true)
    }

    private func requestExport() {
        guard let coordinator = exportCoordinator else {
            presentFeatureFailure(
                title: NSLocalizedString("Unable to export wallet", comment: "Export failure alert title"),
                message: NSLocalizedString("Export is unavailable right now. Nothing was changed.", comment: "Export unavailable alert message")
            )
            return
        }
        guard let snapshot = cdHelper.walletSnapshot(cdWallet) else {
            presentFeatureFailure(
                title: NSLocalizedString("Unable to export wallet", comment: "Export failure alert title"),
                message: NSLocalizedString("The wallet's financial data couldn't be read. Nothing was exported.", comment: "Export data unreadable alert message")
            )
            return
        }
        coordinator.requestExport(
            from: self,
            wallet: snapshot,
            sourceItem: optionsItem
        )
    }

    private func presentFeatureFailure(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: "Dismiss alert"), style: .default))
        present(alert, animated: true)
    }

    // MARK: - Wallet lifecycle

    private func toggleArchive() {
        let archiving = !isArchived
        guard cdHelper.setArchived(cdWallet, archived: archiving) else {
            let alert = UIAlertController(
                title: archiving
                    ? NSLocalizedString("Unable to archive wallet", comment: "Archive wallet failure title")
                    : NSLocalizedString("Unable to restore wallet", comment: "Restore wallet failure title"),
                message: NSLocalizedString("Nothing was changed. Please try again.", comment: "Wallet mutation failure message"),
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
            present(alert, animated: true)
            return
        }
        reloadTable()
        rebuildNavigationItems()
    }

    // MARK: - Table view data source
    override func numberOfSections(in tableView: UITableView) -> Int {
        if showsEmptyResults { return 2 }
        return headers.count + 1
    }

    /// Rows in section 0 that show wallet status: cash always, card when present.
    private var statusRowCount: Int {
        (cdWallet.walletCreditCardCurrency == nil && cdWallet.walletCreditCardExpense == 0) ? 1 : 2
    }

    private var budgetRowIndex: Int { statusRowCount }

    private var historyTitleRowIndex: Int { statusRowCount + 1 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0:
            // Status row(s) + budget summary row + transaction history title.
            return statusRowCount + 2
        default:
            if showsEmptyResults { return 1 }
            guard sections.indices.contains(section - 1) else { return 0 }
            return sections[section - 1].count
        }
    }

    func showWalletStatus(_ walletStat: WalletStatusType, data cdWallet: Wallet, forRow indexPath: IndexPath) -> WalletStatusCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "WalletStatusCell", for: indexPath) as! WalletStatusCell
        cell.nf = NumberFormatter()
        cell.enumWalletStat = walletStat
        cell.cdWallet = cdWallet
        return cell
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch indexPath.section {
        // First section which contains status, budget summary and history title
        case 0:
            if indexPath.row < statusRowCount {
                return showWalletStatus(indexPath.row == 0 ? .cash : .cc, data: cdWallet, forRow: indexPath)
            }
            if indexPath.row == budgetRowIndex {
                return budgetSummaryCell(for: indexPath)
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: "TransactionHistoryTitleHeader", for: indexPath)
            configureHistoryTitleCell(cell)
            return cell

        // The rest of other sections which consists of cell transaction history.
        default:
            if showsEmptyResults {
                let cell = tableView.dequeueReusableCell(withIdentifier: "EmptyResultCell", for: indexPath)
                cell.textLabel?.text = NSLocalizedString("No transactions match your search", comment: "Empty search results message")
                cell.detailTextLabel?.text = nil
                cell.accessibilityIdentifier = "NoTransactionResults"
                return cell
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: TransactionHistoryCell.ReuseID()) as! TransactionHistoryCell

            cell.selectionStyle = .default
            cell.cdTransaction = sections[indexPath.section - 1][indexPath.row]
            cell.accessibilityIdentifier = "TransactionRow"

            return cell
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        switch indexPath.section {
        case 0:
            if indexPath.row == budgetRowIndex && !isArchived {
                presentBudgetEditor()
            }
        default:
            if showsEmptyResults { break }
            performSegue(withIdentifier: "viewTransactionDetail", sender: self)
        }
        self.tableView.deselectRow(at: indexPath, animated: true)
    }

    // MARK: - TableView Section Header
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch section {
        case 0:
            return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
        default:
            if showsEmptyResults { return nil }
            // Return custom header based on the sorting
            guard headers.indices.contains(section - 1) else { return nil }
            let header = tableView.dequeueReusableHeaderFooterView(withIdentifier: TransactionHistoryHeader.ReuseID()) as! TransactionHistoryHeader
            header.transactionDate = headers[section - 1]
            return header
        }
    }

    // MARK: - Swipe to Delete
    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.section > 0, !isArchived, !showsEmptyResults else { return nil }
        guard sections.indices.contains(indexPath.section - 1),
              sections[indexPath.section - 1].indices.contains(indexPath.row) else { return nil }
        let transaction = sections[indexPath.section - 1][indexPath.row]

        // The protected opening balance entry is never deletable.
        if transaction.transCategory == CoreDataHelper.openingBalanceCategory { return nil }

        let delete = UIContextualAction(style: .destructive, title: NSLocalizedString("Delete", comment: "Delete transaction action")) { [weak self] _, _, completion in
            // Complete the swipe first so the confirmation alert can present.
            completion(true)
            guard let self = self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                let alert = UIAlertController(
                    title: NSLocalizedString("Delete Transaction?", comment: "Delete transaction confirmation title"),
                    message: NSLocalizedString("This permanently removes the transaction from the wallet.", comment: "Delete transaction confirmation message"),
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
                alert.addAction(UIAlertAction(title: NSLocalizedString("Delete", comment: "Delete transaction action"), style: .destructive) { _ in
                    if self.cdHelper.deleteTransaction(transaction) {
                        self.tableView.reloadData()
                    } else {
                        let failure = UIAlertController(
                            title: NSLocalizedString("Unable to delete transaction", comment: "Delete transaction failure title"),
                            message: NSLocalizedString("Nothing was removed. Please try again.", comment: "Delete transaction failure message"),
                            preferredStyle: .alert
                        )
                        failure.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
                        self.present(failure, animated: true)
                    }
                })
                self.present(alert, animated: true)
            }
        }
        delete.accessibilityLabel = NSLocalizedString("Delete transaction", comment: "Delete transaction accessibility label")
        return UISwipeActionsConfiguration(actions: [delete])
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        switch section {
        case 0:
            return CGFloat.leastNonzeroMagnitude
        default:
            return showsEmptyResults ? CGFloat.leastNonzeroMagnitude : 50
        }
    }

    // MARK: - TableView Section Footer

    private static let standardFooterHeight: CGFloat = 18
    private static let lastSectionFooterHeight: CGFloat = FloatingAddButton.diameter

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        switch section {
        case 0:
            return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
        default:
            guard !isArchived, !showsEmptyResults else { return nil }
            let footer = tableView.dequeueReusableHeaderFooterView(withIdentifier: TransactionHistoryFooter.ReuseID())
            return footer
        }
    }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        switch section {
        case 0:
            return CGFloat.leastNonzeroMagnitude
        default:
            guard !isArchived, !showsEmptyResults else { return CGFloat.leastNonzeroMagnitude }
            if section == tableView.numberOfSections - 1 {
                return Self.lastSectionFooterHeight
            }
            return Self.standardFooterHeight
        }
    }

    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
        if segue.identifier == "OpenNewTrasaction" {
            let navcon = segue.destination as! UINavigationController
            let newTransView = navcon.viewControllers[0] as! NewTransactionController
            newTransView.cdHelper = self.cdHelper
            newTransView.prevDelegate = self
            newTransView.cdWallet = self.cdWallet
        } else if segue.identifier == "viewTransactionDetail" {
            let navcon = segue.destination as! UINavigationController
            let transDetailView = navcon.viewControllers[0] as! TransactionDetailController
            guard let rowSelected = tableView.indexPathForSelectedRow,
                  sections.indices.contains(rowSelected.section - 1),
                  sections[rowSelected.section - 1].indices.contains(rowSelected.row) else { return }
            transDetailView.cdWallet = self.cdWallet
            transDetailView.cdTransaction = sections[rowSelected.section - 1][rowSelected.row]
            transDetailView.coreDataHlp = self.cdHelper
            transDetailView.onTransactionUpdated = { [weak self] in
                self?.reloadTable()
            }
        } else if segue.identifier == "updateWallet" {
            let navCon = segue.destination as! UINavigationController
            let newWallet = navCon.viewControllers[0] as! NewWalletController

            // ini buat nge nil
            newWallet.walletCollections = nil
            newWallet.cdHelper = self.cdHelper
            // Pass the wallet being edited so the shared form can pre-fill
            // name/thumbnail, and a delegate to refresh this screen on save.
            newWallet.editWallet = self.cdWallet
            newWallet.prevDelegate = self
            newWallet.settings = self.settings
        }
    }
}

extension WalletDetailController: PreviousPageDelegate {
    func reloadTable() {
        // Re-resolve the wallet by persistent object identity (never by name or
        // array position) so an in-place metadata edit keeps the same record.
        let objectID = cdWallet.objectID
        cdWallet = cdHelper.getSpecificWallet(matching: objectID) ?? cdWallet
        refreshSectionsFromStore()
        self.tableView.reloadData()
        rebuildNavigationItems()
        PerformanceSignposts.endSaveCommit()
    }
}

extension WalletDetailController: UISearchResultsUpdating {}
extension WalletDetailController: UISearchBarDelegate {}
extension WalletDetailController: UIAdaptivePresentationControllerDelegate {
    /// Interactive dismissal of the budget sheet still refreshes the summary.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        reloadTable()
    }
}

/// Keeps the Insights large title working in the wallet navigation stack while
/// restoring the preceding navigation bar preference when Insights is popped.
private final class InsightsHostingController: UIHostingController<InsightsView> {
    private var previousPrefersLargeTitles: Bool?

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard let navigationController = navigationController else { return }
        if previousPrefersLargeTitles == nil {
            previousPrefersLargeTitles = navigationController.navigationBar.prefersLargeTitles
        }
        navigationController.navigationBar.prefersLargeTitles = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard let previous = previousPrefersLargeTitles else { return }
        navigationController?.navigationBar.prefersLargeTitles = previous
        previousPrefersLargeTitles = nil
    }
}
