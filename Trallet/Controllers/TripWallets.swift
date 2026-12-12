//
//  TripWallets.swift
//  Trallet
//
//  Created by Nicholas on 28/04/21.
//

import UIKit
import SwiftUI

struct TripWalletsSwiftUIWrapper: UIViewControllerRepresentable {
    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {

    }

    func makeUIViewController(context: Context) -> UINavigationController {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        let wallets = storyboard.instantiateViewController(withIdentifier: "TripWallets") as! TripWallets
        return UINavigationController(rootViewController: wallets)
    }
}

class TripWallets: UITableViewController {
    var cdHelper = CoreDataHelper()

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        self.navigationItem.leftBarButtonItem = self.editButtonItem
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "AddWalletButton"
        tableView.accessibilityIdentifier = "WalletList"
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        cdHelper.load()
        tableView.reloadData()
    }

    // MARK: - TableView Data Source
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        // Empty state
        switch cdHelper.walletsArray.count {
        case 0:
            tableView.setEmptyView(title: "Traveling really soon? 🛫", message: "Add your new travel wallet by clicking the + button on the top-right corner")
        default:
            tableView.restore()
        }
        
        return cdHelper.walletsArray.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "WalletView", for: indexPath) as! WalletCell

        // Configure the cell...
        cell.cdWallet = cdHelper.walletsArray[indexPath.row]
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
    
    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        guard cdHelper.walletsArray.indices.contains(indexPath.row) else { return }
        let wallet = cdHelper.walletsArray[indexPath.row]

        let alert = UIAlertController(
            title: "Delete Wallet?",
            message: "This permanently deletes the wallet and all of its transactions.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            if self.cdHelper.deleteWallet(wallet) {
                self.tableView.reloadData()
            } else {
                let failure = UIAlertController(
                    title: "Unable to delete wallet",
                    message: "Nothing was removed. Please try again.",
                    preferredStyle: .alert
                )
                failure.addAction(UIAlertAction(title: "Okay", style: .default))
                self.present(failure, animated: true)
            }
        })
        present(alert, animated: true)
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
        case "OpenWalletDetail":
            let dest = segue.destination as! WalletDetailController
            dest.cdHelper = self.cdHelper
            guard let indexPath = self.tableView.indexPathForSelectedRow else { return }
            dest.cdWallet = cdHelper.getSpecificWallet(at: indexPath.row) // Get this from selected row
        default:
            AppLog.ui.error("Unhandled segue in wallet list")
        }
    }
}

