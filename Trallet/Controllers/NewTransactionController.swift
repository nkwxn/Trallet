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
    var amountMoney: Money?
    var paymentType: WalletStatusType? // can be used for payment type

    /// Stable operation identity so repeated Save taps and retries reuse the
    /// same transaction instead of creating duplicates.
    private let draftOperationID = UUID()
    /// Tracks whether the user changed anything, for unsaved-change cancel.
    private var hasUnsavedChanges = false
    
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
            self.navigationItem.title = NSLocalizedString("Update Transaction", comment: "Navigation title when editing a transaction")
            
            // Set the values
            switch transTBU?.transType {
            case "Income":
                self.type = .income
            default:
                self.type = .expense
            }
            self.category = transTBU?.transCategory
            self.dateTime = transTBU?.transDateTime
            if let currency = cdWallet?.walletBaseCurrency.flatMap(CurrencyMetadata.init),
               let amount = transTBU?.transAmount {
                self.amountMoney = Money.legacy(amount, currency: currency).money
            }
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
        tableView.accessibilityLabel = NSLocalizedString("Transaction form", comment: "Accessibility label for the transaction form")
        btnDone.accessibilityIdentifier = "SaveTransactionButton"
        navigationController?.isModalInPresentation = false
    }
    
    // Top bar button
    @IBAction func BarButtonPressed(_ sender: UIBarButtonItem) {
        if sender.isEqual(self.btnDone) {
            guard !isSaving else { return }
            isSaving = true
            btnDone.isEnabled = false
            defer {
                isSaving = false
                btnDone.isEnabled = true
            }
            saveDraft()
        } else {
            confirmCancel()
        }
    }

    private func saveDraft() {
        if self.type == .income {
            // Top-ups are cash funding; card is never applicable.
            self.paymentType = .cash
        }

        guard let safeType = self.type,
              let safeCategory = self.category,
              let safeDateTime = self.dateTime,
              let safePaymentMethod = self.paymentType else {
            showAlert()
            return
        }

        if safeCategory == CoreDataHelper.openingBalanceCategory {
            showProtectedEntryAlert()
            return
        }

        guard let amount = self.amountMoney, !amount.isZero, !amount.isNegative else {
            showAlert(
                title: NSLocalizedString("Unable to save transaction", comment: "Transaction save validation alert title"),
                message: NSLocalizedString("Enter an amount greater than zero using the wallet currency.", comment: "Transaction amount validation message")
            )
            return
        }

        if self.transTBU == nil {
            PerformanceSignposts.beginSaveCommit()
        }
        let didSave: Bool
        if let transTBU = self.transTBU {
            didSave = self.cdHelper.updateTransaction(
                for: transTBU,
                on: self.cdWallet,
                type: safeType,
                category: safeCategory,
                date: safeDateTime,
                amount: amount,
                paymentMethod: safePaymentMethod,
                location: self.locationItem,
                manualLocationName: self.manualLocationName,
                note: self.notes,
                attachments: self.attachments,
                operationID: draftOperationID
            )
        } else {
            didSave = self.cdHelper.createTransaction(
                self.cdWallet,
                for: safeType,
                category: safeCategory,
                date: safeDateTime,
                amount: amount,
                paymentMethod: safePaymentMethod,
                location: self.locationItem,
                manualLocationName: self.manualLocationName,
                note: self.notes,
                attachments: self.attachments,
                operationID: draftOperationID
            )
        }

        if didSave {
            hasUnsavedChanges = false
            navigationController?.isModalInPresentation = false
            // Refresh the underlying wallet before the dismissal animation so
            // the committed row is already visible when the sheet slides away.
            self.prevDelegate?.reloadTable()
            self.dismiss(animated: true) {
                PerformanceSignposts.endSaveCommit()
            }
        } else {
            PerformanceSignposts.endSaveCommit()
            showSaveFailedAlert()
        }
    }

    /// Cancelling a modified draft asks before discarding; an untouched form
    /// dismisses normally and never mutates committed data.
    private func confirmCancel() {
        guard hasUnsavedChanges else {
            self.dismiss(animated: true)
            return
        }
        let alert = UIAlertController(
            title: NSLocalizedString("Discard changes?", comment: "Discard draft confirmation title"),
            message: NSLocalizedString("Your unsaved transaction will be lost.", comment: "Discard draft confirmation message"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Keep Editing", comment: "Continue editing action"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Discard", comment: "Discard draft action"), style: .destructive) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        present(alert, animated: true)
    }

    private func markDirty() {
        hasUnsavedChanges = true
        navigationController?.isModalInPresentation = true
    }
    
    // Show the alert
    func showAlert(title: String = NSLocalizedString("Unable to create new transaction", comment: "Transaction validation alert title"), message: String = NSLocalizedString("Please check all of the required fields", comment: "Missing transaction field validation")) {
        let alertView = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertView.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
        self.present(alertView, animated: true)
    }
    
    func showSaveFailedAlert() {
        let alertView = UIAlertController(title: NSLocalizedString("Couldn't save your changes", comment: "Transaction save failure title"), message: NSLocalizedString("Your changes are still here. Try again.", comment: "Transaction save failure message"), preferredStyle: .alert)
        alertView.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
        self.present(alertView, animated: true)
    }
    
    func showProtectedEntryAlert() {
        let alertView = UIAlertController(title: NSLocalizedString("Opening balance can't be edited", comment: "Protected opening balance title"), message: NSLocalizedString("This entry protects the starting cash of the wallet. Add a transaction instead.", comment: "Protected opening balance message"), preferredStyle: .alert)
        alertView.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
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
            cell.textLabel?.text = NSLocalizedString("Category", comment: "Transaction form category row")
            cell.accessibilityIdentifier = "TransactionCategoryRow"
            if let type = self.type,
               let cat = self.category {
                cell.detailTextLabel?.text = "\(type.displayName): \(cat)"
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
            cell.textLabel?.text = NSLocalizedString("Location", comment: "Transaction form location row")
            cell.accessibilityIdentifier = "TransactionLocationRow"
            cell.detailTextLabel?.text = self.locationItem?.name ?? self.manualLocationName
            
            return cell
        case 3:
            let cell = tableView.dequeueReusableCell(withIdentifier: "AmountSpent", for: indexPath) as! TransactionAmountSpentCell

            // Configure the cell...
            cell.delegate = self
            cell.cdWallet = self.cdWallet
            cell.txtFieldAmount.accessibilityIdentifier = "TransactionAmountField"
            cell.prefill(amountMoney)

            return cell
        case 4:
            let cell = tableView.dequeueReusableCell(withIdentifier: "StandardCell", for: indexPath)

            // Configure the cell...
            cell.textLabel?.text = NSLocalizedString("Payment Method", comment: "Transaction form payment method row")
            cell.accessibilityIdentifier = "TransactionPaymentMethodRow"
            if self.type == .income {
                cell.detailTextLabel?.text = NSLocalizedString("Cash (top-up)", comment: "Payment method for income top-ups")
            } else if let trx = transTBU, trx.transPaymentMethod != nil {
                cell.detailTextLabel?.text = trx.transPaymentMethod.map(PaymentMethod.localizedDisplayName(forPersisted:))
            } else if let paymentType = self.paymentType {
                cell.detailTextLabel?.text = paymentType.displayName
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
            cell.imgArray = attachments
            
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

        // Type transitions: top-ups are cash funded and never card. Switching
        // back to an expense keeps a compatible method, defaulting to cash.
        if transactionType == .income {
            self.paymentType = .cash
        } else if self.paymentType == nil {
            self.paymentType = .cash
        }

        markDirty()
        tableView.beginUpdates()
        tableView.endUpdates()
    }
    
    // MARK: - Location Options
    
    private func presentLocationOptions() {
        let sheet = UIAlertController(title: NSLocalizedString("Location", comment: "Location options sheet title"), message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Choose on Map", comment: "Pick location on map action"), style: .default) { [weak self] _ in
            self?.performSegue(withIdentifier: "openMap", sender: self)
        })
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Enter Name Manually", comment: "Type a location name action"), style: .default) { [weak self] _ in
            self?.promptManualLocation()
        })
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Clear Location", comment: "Clear transaction location action"), style: .destructive) { [weak self] _ in
            self?.locationItem = nil
            self?.manualLocationName = nil
            self?.locationKeyword = nil
            self?.markDirty()
            self?.tableView.reloadRows(at: [IndexPath(row: 2, section: 0)], with: .automatic)
        })
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = tableView
            popover.sourceRect = tableView.rectForRow(at: IndexPath(row: 2, section: 0))
        }
        present(sheet, animated: true)
    }
    
    private func promptManualLocation() {
        let alert = UIAlertController(title: NSLocalizedString("Enter Location", comment: "Manual location alert title"), message: nil, preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = NSLocalizedString("Location name", comment: "Manual location name placeholder")
            field.accessibilityIdentifier = "ManualLocationField"
        }
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Save", comment: "Save manual location action"), style: .default) { [weak self, weak alert] _ in
            guard let self = self else { return }
            let name = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
            self.locationItem = nil
            self.manualLocationName = (name?.isEmpty ?? true) ? nil : name
            self.markDirty()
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
            // Top-ups are cash funding; card selection is not offered.
            guard self.type != .income else { return }
            let actionSheet = UIAlertController(title: NSLocalizedString("Choose Payment Method", comment: "Payment method picker title"), message: nil, preferredStyle: .actionSheet)
            actionSheet.addAction(UIAlertAction(title: PaymentMethod.cash.displayName, style: .default, handler: { alert in
                tableView.cellForRow(at: indexPath)?.detailTextLabel?.text = PaymentMethod.cash.displayName
                self.paymentType = .cash
                self.markDirty()
            }))
            actionSheet.addAction(UIAlertAction(title: PaymentMethod.card.displayName, style: .default, handler: { alert in
                tableView.cellForRow(at: indexPath)?.detailTextLabel?.text = PaymentMethod.card.displayName
                self.paymentType = .cc
                self.markDirty()
            }))
            actionSheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel, handler: nil))
            if let popover = actionSheet.popoverPresentationController {
                popover.sourceView = tableView
                popover.sourceRect = tableView.rectForRow(at: indexPath)
            }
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
        markDirty()
    }

    // Date and time delegate
    func fetchDateTime(_ dateTime: Date) {
        self.dateTime = dateTime
        markDirty()
    }

    // Amount delegate
    func transactionAmount(text: String?, money: Money?) {
        self.amountMoney = money
        markDirty()
    }

    // Notes delegate
    func transactionNote(_ note: String?) {
        self.notes = note
        markDirty()
    }

    // Attachments cell delegate to import images
    func sendAttachments(_ images: [UIImage]) {
        self.attachments = images
        markDirty()
    }
}

extension NewTransactionController: SelectLocationDelegate {
    func locationSelected(_ location: MKMapItem) {
        self.manualLocationName = nil
        self.locationItem = location
        markDirty()
    }
}
