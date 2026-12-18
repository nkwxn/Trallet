//
//  TripWallets.swift
//  Trallet
//
//  Created by Nicholas on 28/04/21.
//

import UIKit
import SwiftUI

struct TripWalletsSwiftUIWrapper: UIViewControllerRepresentable {
    let settings: SettingsService
    let exportService: ExportService?

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {

    }

    func makeUIViewController(context: Context) -> UINavigationController {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        let wallets = storyboard.instantiateViewController(withIdentifier: "TripWallets") as! TripWallets
        wallets.settings = settings
        wallets.exportService = exportService
        let navigationController = UINavigationController(rootViewController: wallets)
        // Paint the brand background behind the whole hosted view, including the
        // horizontal safe-area strips on iPad/Duo, so no system white shows through.
        navigationController.view.backgroundColor = UIColor(named: "BackgroundColor")
        return navigationController
    }
}

class TripWallets: UITableViewController {
    var cdHelper = CoreDataHelper()
    var settings: SettingsService?
    var exportService: ExportService?

    private enum WalletFilter: Int {
        case active = 0
        case archived = 1
    }

    private var filter = WalletFilter.active
    private let filterControl = UISegmentedControl(items: [
        NSLocalizedString("Active", comment: "Active wallets filter segment"),
        NSLocalizedString("Archived", comment: "Archived wallets filter segment")
    ])

    private var currentWallets: [Wallet] {
        filter == .archived ? cdHelper.archivedWallets : cdHelper.activeWallets
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        self.navigationItem.leftBarButtonItem = self.editButtonItem
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "AddWalletButton"
        tableView.accessibilityIdentifier = "WalletList"
        tableView.accessibilityLabel = NSLocalizedString("Wallets", comment: "Accessibility label for the wallet list")
        configureFilterControl()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        PerformanceSignposts.endLaunchToList()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        cdHelper.load()
        tableView.reloadData()
    }

    private func configureFilterControl() {
        filterControl.selectedSegmentIndex = WalletFilter.active.rawValue
        filterControl.accessibilityIdentifier = "WalletArchiveFilter"
        filterControl.addTarget(self, action: #selector(filterChanged(_:)), for: .valueChanged)

        let container = UIView(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 52))
        container.backgroundColor = .clear
        filterControl.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(filterControl)
        // Pin to the safe-area guide so the control lines up with the wallet cards
        // on devices with side insets (landscape iPad, Duo), keeping 16pt padding.
        NSLayoutConstraint.activate([
            filterControl.leadingAnchor.constraint(equalTo: container.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            filterControl.trailingAnchor.constraint(equalTo: container.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            filterControl.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        tableView.tableHeaderView = container
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        if header.frame.width != tableView.bounds.width {
            header.frame.size.width = tableView.bounds.width
            tableView.tableHeaderView = header
        }
    }

    @objc private func filterChanged(_ sender: UISegmentedControl) {
        filter = sender.selectedSegmentIndex == WalletFilter.archived.rawValue ? .archived : .active
        tableView.reloadData()
    }

    // MARK: - TableView Data Source

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        // Empty state
        switch currentWallets.count {
        case 0:
            if filter == .archived {
                tableView.setEmptyView(title: NSLocalizedString("No archived wallets", comment: "Empty archived wallets title"), message: NSLocalizedString("Archive a wallet to keep its history without adding new transactions.", comment: "Empty archived wallets message"))
            } else {
                tableView.setEmptyView(title: NSLocalizedString("Traveling really soon", comment: "Empty wallet list title"), message: NSLocalizedString("Create a wallet to track your travel spending by tapping the + button.", comment: "Empty wallet list message"))
            }
        default:
            tableView.restore()
        }

        return currentWallets.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "WalletView", for: indexPath) as! WalletCell

        // Configure the cell...
        cell.cdWallet = currentWallets[indexPath.row]
        cell.accessibilityIdentifier = "WalletCell"

        return cell
    }

    // MARK: - TableView Delegate Methods
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        performSegue(withIdentifier: "OpenWalletDetail", sender: self)
//        tableView.cellForRow(at: indexPath)?.isSelected = false
    }

    override func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        return .delete
    }

    /// Swipe actions put Archive/Restore next to the destructive Delete so the
    /// reversible lifecycle action is available directly from the list.
    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard currentWallets.indices.contains(indexPath.row) else { return nil }
        let wallet = currentWallets[indexPath.row]
        let isArchived = wallet.archivedAt != nil

        let archive = UIContextualAction(style: .normal, title: isArchived
            ? NSLocalizedString("Restore", comment: "Restore archived wallet action")
            : NSLocalizedString("Archive", comment: "Archive wallet action")) { [weak self] _, _, completion in
            guard let self = self else {
                completion(false)
                return
            }
            let archiving = wallet.archivedAt == nil
            if self.cdHelper.setArchived(wallet, archived: archiving) {
                // Show the result of the move in the tab the wallet now
                // belongs to, rather than leaving it silently vanished.
                self.setFilter(archiving ? .archived : .active)
                completion(true)
            } else {
                completion(false)
                self.presentLifecycleFailure(title: archiving
                    ? NSLocalizedString("Unable to archive wallet", comment: "Archive wallet failure title")
                    : NSLocalizedString("Unable to restore wallet", comment: "Restore wallet failure title"))
            }
        }
        archive.image = UIImage(systemName: isArchived ? "arrow.uturn.backward.circle" : "archivebox")
        archive.backgroundColor = isArchived ? AppColors.successTextUIColor : AppColors.actionFillUIColor

        let delete = UIContextualAction(style: .destructive, title: NSLocalizedString("Delete", comment: "Delete wallet action")) { [weak self] _, _, completion in
            // Complete the swipe before presenting the confirmation alert.
            completion(true)
            guard let self = self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                self.confirmDelete(wallet)
            }
        }
        delete.image = UIImage(systemName: "trash")

        return UISwipeActionsConfiguration(actions: [delete, archive])
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, currentWallets.indices.contains(indexPath.row) else { return }
        confirmDelete(currentWallets[indexPath.row])
    }

    private func setFilter(_ newFilter: WalletFilter) {
        filter = newFilter
        filterControl.selectedSegmentIndex = newFilter.rawValue
        tableView.reloadData()
    }

    private func confirmDelete(_ wallet: Wallet) {
        let alert = UIAlertController(
            title: NSLocalizedString("Delete Wallet?", comment: "Delete wallet confirmation title"),
            message: NSLocalizedString("This permanently deletes the wallet, all of its transactions and its receipts. Archive instead to keep them.", comment: "Delete wallet confirmation message"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Delete", comment: "Delete wallet action"), style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            if self.cdHelper.deleteWallet(wallet) {
                self.tableView.reloadData()
            } else {
                self.presentLifecycleFailure(title: NSLocalizedString("Unable to delete wallet", comment: "Delete wallet failure title"))
            }
        })
        present(alert, animated: true)
    }

    private func presentLifecycleFailure(title: String) {
        let failure = UIAlertController(
            title: title,
            message: NSLocalizedString("Nothing was changed. Please try again.", comment: "Wallet mutation failure message"),
            preferredStyle: .alert
        )
        failure.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
        present(failure, animated: true)
    }

    // MARK: - Navigation
    // For the segues that will pass the data back and forth
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        switch segue.identifier {
        case "addNewWallet":
            // Data yg perlu di pass: CDHelper, this view (biar bs reload tableviewcell after adding wallet)
            let navCon = segue.destination as! UINavigationController
            let newWallet = navCon.viewControllers[0] as! NewWalletController

            newWallet.walletCollections = self
            newWallet.cdHelper = self.cdHelper
            newWallet.settings = self.settings
        case "OpenWalletDetail":
            let dest = segue.destination as! WalletDetailController
            dest.cdHelper = self.cdHelper
            dest.settings = self.settings
            dest.exportService = self.exportService
            guard let indexPath = self.tableView.indexPathForSelectedRow,
                  currentWallets.indices.contains(indexPath.row) else { return }
            // Resolve by stable object identity from the visible list, never by
            // the unfiltered array position.
            dest.cdWallet = currentWallets[indexPath.row]
        default:
            AppLog.ui.error("Unhandled segue in wallet list")
        }
    }
}
