//
//  NewTransactionController.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit
import MapKit

protocol PreviousPageDelegate {
    func reloadTable()
}

class NewTransactionController: UITableViewController {
    // Data passed when done button pressed
    // Mandatory data
    var type: TransactionType?
    var category: String?
    var dateTime: Date? = Date()
    var amountMoney: Double?
    var paymentType: WalletStatusType? // can be used for payment type
    
    // Location, Notes, Attachments
    var locationItem: MKMapItem? {
        didSet {
            locationKeyword = locationItem?.name
        }
    }
    
    /// Name-only location entered manually (no coordinates).
    var manualLocationName: String? {
        didSet {
            locationKeyword = manualLocationName
        }
    }
    
    var locationKeyword: String? {
        didSet {
            let rowTV = self.tableView.cellForRow(at: IndexPath(row: 2, section: 0))
            rowTV?.detailTextLabel?.text = locationKeyword
        }
    }
    
    var notes: String?
    var attachments: [UIImage]? = [UIImage]()
    
    // Data passed through and set into a controller
    var prevDelegate: PreviousPageDelegate?
    var cdHelper: CoreDataHelper!
    private var isSaving = false
    var cdWallet: Wallet! {
        didSet {

        }
    }
    
    // If we want to make it update transaction instead
    var transTBU: Transaction? {
        didSet {
            self.navigationItem.title = "Update Transaction"
            
            // Set the values
            switch transTBU?.transType {
            case "Income":
                self.type = .income
            default:
                self.type = .expense
            }
            self.category = transTBU?.transCategory
            self.dateTime = transTBU?.transDateTime
            self.amountMoney = transTBU?.transAmount
            switch transTBU?.transPaymentMethod {
            case "Cash":
                self.paymentType = .cash
            case "Credit Card":
                self.paymentType = .cc
            default:
                self.paymentType = .none
            }
            self.locationItem = transTBU?.transLocationItem as? MKMapItem
            if self.locationItem == nil, let locationName = transTBU?.locationName {
                self.manualLocationName = locationName
            }
            self.notes = transTBU?.transNotes
            let migratedAttachments = (transTBU?.attachments as? Set<Attachment> ?? [])
                .sorted { $0.sortOrder < $1.sortOrder }
                .compactMap { $0.content.flatMap(UIImage.init(data:)) }
            self.attachments = migratedAttachments.isEmpty
                ? (transTBU?.transAttachments as? [UIImage] ?? [UIImage]())
                : migratedAttachments
            
            // Confirm if everything alright
        }
    }
    
    @IBOutlet weak var btnDone: UIBarButtonItem!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        btnDone.accessibilityIdentifier = "SaveTransactionButton"
        
        // Uncomment the following line to preserve selection between presentations
        // self.clearsSelectionOnViewWillAppear = false
        
        // Uncomment the following line to display an Edit button in the navigation bar for this view controller.
        // self.navigationItem.rightBarButtonItem = self.editButtonItem
        
    }
    
    // Top bar button
    @IBAction func BarButtonPressed(_ sender: UIBarButtonItem) {
        if sender.isEqual(self.btnDone) {
            guard !isSaving else { return }
            isSaving = true
            defer { isSaving = false }
            if let transTBU = self.transTBU {
                // Should update transaction
                if self.type == .income {
                    self.paymentType = .cash
                }
                
                if let safeType = self.type,
                   let safeCategory = self.category,
                   let safeDateTime = self.dateTime,
                   let safeAmount = self.amountMoney,
                   let safePaymentMethod = self.paymentType {
                    if safeCategory == CoreDataHelper.openingBalanceCategory {
                        showProtectedEntryAlert()
                        return
                    }
                    
                    guard safeAmount > 0 else {
                        showAlert(title: "Unable to save transaction", message: "Enter an amount greater than zero")
                        return
                    }
                    
                    let didUpdate = self.cdHelper.updateTransaction(
                        for: transTBU,
                        on: self.cdWallet,
                        type: safeType,
                        category: safeCategory,
                        date: safeDateTime,
                        amount: safeAmount,
                        paymentMethod: safePaymentMethod,
                        location: self.locationItem,
                        manualLocationName: self.manualLocationName,
                        note: self.notes,
                        attachments: self.attachments
                    )
                    
                    if didUpdate {
                        self.dismiss(animated: true) {
                            self.prevDelegate?.reloadTable()
                        }
                    } else {
                        showSaveFailedAlert()
                    }
                } else {
                    showAlert(title: "Unable to save transaction")
                }
            } else {
                // If any field is empty, show alert message unable to add new transaction
                if self.type == .income {
                    self.paymentType = .cash
                }
                
                if let safeType = self.type,
                   let safeCategory = self.category,
                   let safeDateTime = self.dateTime,
                   let safeAmount = self.amountMoney,
                   let safePaymentMethod = self.paymentType {
                    
                    let didCreate = self.cdHelper.createTransaction(
                        self.cdWallet,
                        for: safeType,
                        category: safeCategory,
                        date: safeDateTime,
                        amount: safeAmount,
                        paymentMethod: safePaymentMethod,
                        location: self.locationItem,
                        manualLocationName: self.manualLocationName,
                        note: self.notes,
                        attachments: self.attachments
                    )
                    
                    if didCreate {
                        self.dismiss(animated: true) {
                            self.prevDelegate?.reloadTable()
                        }
                    } else {
                        showSaveFailedAlert()
                    }
                    
                } else {
                    showAlert()
                }
            }
        } else {
            self.dismiss(animated: true)
        }
    }
    
    // Show the alert
    func showAlert(title: String = "Unable to create new transaction", message: String = "Please check all of the required fields") {
        let alertView = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertView.addAction(UIAlertAction(title: "Okay", style: .default))
        self.present(alertView, animated: true)
    }
    
    func showSaveFailedAlert() {
        let alertView = UIAlertController(title: "Couldn't save your changes", message: "Your changes are still here. Try again.", preferredStyle: .alert)
        alertView.addAction(UIAlertAction(title: "Okay", style: .default))
        self.present(alertView, animated: true)
    }
    
    func showProtectedEntryAlert() {
        let alertView = UIAlertController(title: "Opening balance can't be edited", message: "This entry protects the starting cash of the wallet. Add a transaction instead.", preferredStyle: .alert)
        alertView.addAction(UIAlertAction(title: "Okay", style: .default))
        self.present(alertView, animated: true)
    }
    
    // MARK: - Table view data source
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        // #warning Incomplete implementation, return the number of rows
        return 7
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch indexPath.row {
        case 0:
            let cell = tableView.dequeueReusableCell(withIdentifier: "StandardCell", for: indexPath)
            
            // Configure the cell...
            cell.textLabel?.text = "Category"
            cell.accessibilityIdentifier = "TransactionCategoryRow"
            if let type = self.type,
               let cat = self.category {
                cell.detailTextLabel?.text = "\(type.rawValue): \(cat)"
            }
            
            return cell
        case 1:
            let cell = tableView.dequeueReusableCell(withIdentifier: "DateTimePicker", for: indexPath) as! DateTimePickerCell
            guard let dateTime = self.dateTime else { return cell }
            
            // Configure the cell...
            cell.category = .dateTimeTransaction
            cell.pickerDelegate = self
            cell.datePicker.date = dateTime
            cell.accessibilityIdentifier = "TransactionDateRow"
            
            return cell
        case 2:
            let cell = tableView.dequeueReusableCell(withIdentifier: "StandardCell", for: indexPath)
            
            // Configure the cell...
            cell.textLabel?.text = "Location"
            cell.accessibilityIdentifier = "TransactionLocationRow"
            cell.detailTextLabel?.text = self.locationItem?.name ?? self.manualLocationName
            
            return cell
        case 3:
            let cell = tableView.dequeueReusableCell(withIdentifier: "AmountSpent", for: indexPath) as! TransactionAmountSpentCell
            
            // Configure the cell...
            cell.delegate = self
            cell.cdWallet = self.cdWallet
            cell.txtFieldAmount.accessibilityIdentifier = "TransactionAmountField"
            if let amountMoney = amountMoney {
                cell.txtFieldAmount.text = "\(amountMoney)"
            }
            
            return cell
        case 4:
            let cell = tableView.dequeueReusableCell(withIdentifier: "StandardCell", for: indexPath)
            
            // Configure the cell...
            cell.textLabel?.text = "Payment Method"
            cell.accessibilityIdentifier = "TransactionPaymentMethodRow"
            
            if let trx = transTBU {
                cell.detailTextLabel?.text = trx.transPaymentMethod
            }
            
            return cell
        case 5:
            let cell = tableView.dequeueReusableCell(withIdentifier: "Notes", for: indexPath) as! TransactionNotesCell
            
            // Configure the cell...
            cell.delegate = self
            cell.txtNotes.accessibilityIdentifier = "TransactionNotesField"
            
            if let notes = notes {
                cell.txtNotes.text = notes
            }
            
            return cell
        case 6:
            let cell = tableView.dequeueReusableCell(withIdentifier: "AttachmentRow", for: indexPath) as! AttachmentCell
            
            // Configure the cell...
            cell.relatedView = self
            cell.delegate = self
//            cell.imgArray = attachments
            
            return cell
        default:
            let cell = UITableViewCell()
            
            // Configure the cell...
            
            return cell
        }
    }
    
    // atur row height
    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        switch indexPath.row {
        case 4:
            return type == .income ? 0 : tableView.estimatedRowHeight
        default:
            return tableView.estimatedRowHeight
        }
    }
    
    // MARK: - Unwind from Category
    func unwindFromCategory(for transactionType: TransactionType, catName: String) {
        self.type = transactionType
        self.category = catName
        
        tableView.beginUpdates()
        tableView.endUpdates()
    }
    
    // MARK: - Location Options
    
    private func presentLocationOptions() {
        let sheet = UIAlertController(title: "Location", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Choose on Map", style: .default) { [weak self] _ in
            self?.performSegue(withIdentifier: "openMap", sender: self)
        })
        sheet.addAction(UIAlertAction(title: "Enter Name Manually", style: .default) { [weak self] _ in
            self?.promptManualLocation()
        })
        sheet.addAction(UIAlertAction(title: "Clear Location", style: .destructive) { [weak self] _ in
            self?.locationItem = nil
            self?.manualLocationName = nil
            self?.locationKeyword = nil
            self?.tableView.reloadRows(at: [IndexPath(row: 2, section: 0)], with: .automatic)
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = tableView
            popover.sourceRect = tableView.rectForRow(at: IndexPath(row: 2, section: 0))
        }
        present(sheet, animated: true)
    }
    
    private func promptManualLocation() {
        let alert = UIAlertController(title: "Enter Location", message: nil, preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = "Location name"
            field.accessibilityIdentifier = "ManualLocationField"
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            guard let self = self else { return }
            let name = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
            self.locationItem = nil
            self.manualLocationName = (name?.isEmpty ?? true) ? nil : name
            self.tableView.reloadRows(at: [IndexPath(row: 2, section: 0)], with: .automatic)
        })
        present(alert, animated: true)
    }
    
    // MARK: - TableView Delegate Methods
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        switch indexPath.row {
        case 0:
            // Perform segue open the category page
            self.performSegue(withIdentifier: "OpenCategory", sender: self)
        case 2:
            presentLocationOptions()
        case 4:
            // Show Action Sheet for choosing payment method
            let actionSheet = UIAlertController(title: "Choose Payment Method", message: nil, preferredStyle: .actionSheet)
            actionSheet.addAction(UIAlertAction(title: "Cash", style: .default, handler: { alert in
                tableView.cellForRow(at: indexPath)?.detailTextLabel?.text = "Cash"
                self.paymentType = .cash
            }))
            actionSheet.addAction(UIAlertAction(title: "Credit Card", style: .default, handler: { alert in
                tableView.cellForRow(at: indexPath)?.detailTextLabel?.text = "Credit Card"
                self.paymentType = .cc
            }))
            actionSheet.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
            self.present(actionSheet, animated: true, completion: nil)
        default:
            AppLog.ui.error("Unhandled transaction menu action")
        }
        
        tableView.cellForRow(at: indexPath)?.isSelected = false
    }
    
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
    }
    
    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return CGFloat.leastNonzeroMagnitude
    }
    
    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
    }
    
    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return CGFloat.leastNonzeroMagnitude
    }
    
    // MARK: - Navigation
    
    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
        if segue.identifier! == "OpenCategory" {
            let dest = segue.destination as! TransactionCategoriesController
            dest.newTransaction = self
            dest.categoryTableViewCell = tableView.cellForRow(at: IndexPath(row: 0, section: 0))
        } else if segue.identifier! == "openMap" {
            let dest = segue.destination as! SelectLocationViewController
            dest.delegate = self
        }
    }
    
}

extension NewTransactionController: DateTimeCategoryDelegate, TransactionAmountDelegate, TransactionNotesDelegate, AttachmentCellDelegate {
    
    func sendAttachments(_ images: [UIImage]?) {
        self.attachments = images
    }
    
    // Date and time delegate
    func fetchDateTime(_ dateTime: Date) {
        self.dateTime = dateTime
    }
    
    // Amount delegate
    func transactionAmount(number: Double?) {
        self.amountMoney = number
    }
    
    // Notes delegate
    func transactionNote(_ note: String?) {
        self.notes = note
    }
    
    // Attachments cell delegate to import images
    func sendAttachments(_ images: [UIImage]) {
        self.attachments = images
    }
}

extension NewTransactionController: SelectLocationDelegate {
    func locationSelected(_ location: MKMapItem) {
        self.manualLocationName = nil
        self.locationItem = location
    }
}
