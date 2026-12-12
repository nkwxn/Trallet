//
//  WalletDetailController.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit

class WalletDetailController: UITableViewController {
    var cdHelper: CoreDataHelper!
    var cdWallet: Wallet! {
        didSet {
            // Get all of the data
            self.navigationItem.title = cdWallet.walletName
        }
    }
    let nf = NumberFormatter()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Uncomment the following line to preserve selection between presentations
        // self.clearsSelectionOnViewWillAppear = false
        
        // Uncomment the following line to display an Edit button in the navigation bar for this view controller.
        // self.navigationItem.rightBarButtonItem = self.editButtonItem
        nf.numberStyle = .decimal
        nf.minimumFractionDigits = 2
        nf.maximumFractionDigits = 2
        
        tableView.accessibilityIdentifier = "TransactionHistory"
        navigationItem.rightBarButtonItems?.first?.accessibilityIdentifier = "AddTransactionButton"
        navigationItem.rightBarButtonItems?.last?.accessibilityIdentifier = "EditWalletButton"
        
        registerViewsToTableView()
    }
    
    private func registerViewsToTableView() {
        tableView.register(UINib(nibName: "TransactionHistoryCell", bundle: nil), forCellReuseIdentifier: TransactionHistoryCell.ReuseID())
        tableView.register(UINib(nibName: "TransactionHistoryHeader", bundle: nil), forHeaderFooterViewReuseIdentifier: TransactionHistoryHeader.ReuseID())
        tableView.register(UINib(nibName: "TransactionFooter", bundle: nil), forHeaderFooterViewReuseIdentifier: TransactionHistoryFooter.ReuseID())
    }
    
    // MARK: - Table view data source
    override func numberOfSections(in tableView: UITableView) -> Int {
        // #warning Incomplete implementation, return the number of sections
        return cdHelper.getTransactionsHeader(for: cdWallet).count + 1
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0:
            if cdWallet.walletCreditCardCurrency == nil && cdWallet.walletCreditCardExpense == 0 {
                return 2
            } else {
                return 3
            }
        default:
            // Jumlah cell tiap section dengan array of transactionhistory bds tanggal (sorting jan lupa)
            return cdHelper.readAllTransactions(for: cdWallet)[section - 1].count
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
        // First section which contains status
        case 0:
            if cdWallet.walletCreditCardCurrency == nil && cdWallet.walletCreditCardExpense == 0 {
                switch indexPath.row {
                case 0:
                    return showWalletStatus(.cash, data: cdWallet, forRow: indexPath)
                default:
                    let cell = tableView.dequeueReusableCell(withIdentifier: "TransactionHistoryTitleHeader", for: indexPath)
                    return cell
                }
            } else {
                // Show both but depends
                switch indexPath.row {
                case 0:
                    return showWalletStatus(.cash, data: cdWallet, forRow: indexPath)
                case 1:
                    return showWalletStatus(.cc, data: cdWallet, forRow: indexPath)
                default:
                    let cell = tableView.dequeueReusableCell(withIdentifier: "TransactionHistoryTitleHeader", for: indexPath)
                    return cell
                }
            }
            
        // The rest of other sections which consists of cell transaction history.
        default:
            let cell = tableView.dequeueReusableCell(withIdentifier: TransactionHistoryCell.ReuseID()) as! TransactionHistoryCell
            
            cell.selectionStyle = .default
            
            cell.cdTransaction = cdHelper.readAllTransactions(for: cdWallet)[indexPath.section - 1][indexPath.row]
            cell.accessibilityIdentifier = "TransactionRow"
            
            return cell
        }
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        switch indexPath.section {
        case 0:
            print("Nothing to select")
        default:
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
            // Return custom header based on the sorting
            let header = tableView.dequeueReusableHeaderFooterView(withIdentifier: TransactionHistoryHeader.ReuseID()) as! TransactionHistoryHeader
            header.transactionDate = cdHelper.getTransactionsHeader(for: cdWallet)[section-1]
            return header
//            return nil
        }
    }
    
    // MARK: - Swipe to Delete
    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.section > 0 else { return nil }
        let sections = cdHelper.readAllTransactions(for: cdWallet)
        guard indexPath.section - 1 < sections.count,
              indexPath.row < sections[indexPath.section - 1].count else { return nil }
        let transaction = sections[indexPath.section - 1][indexPath.row]

        // The protected opening balance entry is never deletable.
        if transaction.transCategory == CoreDataHelper.openingBalanceCategory { return nil }

        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            // Complete the swipe first so the confirmation alert can present.
            completion(true)
            guard let self = self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                let alert = UIAlertController(
                    title: "Delete Transaction?",
                    message: "This permanently removes the transaction from the wallet.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
                    if self.cdHelper.deleteTransaction(transaction) {
                        self.tableView.reloadData()
                    } else {
                        let failure = UIAlertController(
                            title: "Unable to delete transaction",
                            message: "Nothing was removed. Please try again.",
                            preferredStyle: .alert
                        )
                        failure.addAction(UIAlertAction(title: "Okay", style: .default))
                        self.present(failure, animated: true)
                    }
                })
                self.present(alert, animated: true)
            }
        }
        delete.accessibilityLabel = "Delete transaction"
        return UISwipeActionsConfiguration(actions: [delete])
    }
    
    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        switch section {
        case 0:
            return CGFloat.leastNonzeroMagnitude
        default:
            return 50
        }
    }
    
    // MARK: - TableView Section Footer
    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        switch section {
        case 0:
            return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
        default:
            let footer = tableView.dequeueReusableHeaderFooterView(withIdentifier: TransactionHistoryFooter.ReuseID())
            return footer
//            return nil
        }
    }
    
    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        switch section {
        case 0:
            return CGFloat.leastNonzeroMagnitude
        default:
//            return CGFloat.leastNonzeroMagnitude
            return tableView.sectionFooterHeight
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
            guard let rowSelected = tableView.indexPathForSelectedRow else { return }
            transDetailView.cdWallet = self.cdWallet
            transDetailView.cdTransaction = cdHelper.readAllTransactions(for: cdWallet)[rowSelected.section - 1][rowSelected.row]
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
        }
    }
    
}

extension WalletDetailController: PreviousPageDelegate {
    func reloadTable() {
        self.tableView.reloadData()
        
        // Re-resolve the wallet by persistent object identity (never by name or
        // array position) so an in-place metadata edit keeps the same record.
        let objectID = cdWallet.objectID
        cdWallet = cdHelper.getSpecificWallet(matching: objectID) ?? cdWallet
    }
}
