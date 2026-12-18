//
//  NewWalletController.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit

class NewWalletController: UITableViewController {
    var walletCollections: TripWallets!
    var cdHelper: CoreDataHelper!
    var settings: SettingsService?

    /// Settings are injected along the navigation chain; the app environment is
    /// used only when this screen is built outside that chain.
    private var resolvedSettings: SettingsService? {
        if let settings = settings { return settings }
        return (UIApplication.shared.delegate as? AppDelegate)?.environment.settings
    }
    
    // Edit mode: when set, this screen updates the existing wallet's name and
    // thumbnail instead of creating a new wallet.
    var editWallet: Wallet?
    private var isSaving = false
    var prevDelegate: PreviousPageDelegate?
    
    @IBOutlet weak var btnDone: UIBarButtonItem!
    
    var goingOverseas: Bool = false
    var planningUseCC: Bool = false
    
    // Variables for Core Data Stack Input
    var thumbBG: UIColor?
    var thumbTxt: String?
    var walletName: String?
    var baseCurrency: String?
    var baseCash: Double?
    var originCurrency: String?
    var originCash: Double?
    var moneyChangedDate: Date?
    var ccCurrency: String?
    var ccLimit: Double?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.accessibilityLabel = NSLocalizedString("New wallet", comment: "Accessibility label for the new wallet form")

        // Uncomment the following line to preserve selection between presentations
        // self.clearsSelectionOnViewWillAppear = false

        // Uncomment the following line to display an Edit button in the navigation bar for this view controller.
        // self.navigationItem.rightBarButtonItem = self.editButtonItem
        
        // Seed the form state once. This must not run in viewDidAppear:
        // re-appearing (e.g. after the icon picker is dismissed) would wipe the
        // chosen thumbnail and any pre-filled edit values.
        if let editWallet = editWallet {
            walletName = editWallet.walletName
            thumbTxt = editWallet.walletThumb
            thumbBG = editWallet.walletThumbBG as? UIColor
        }
        if thumbBG == nil {
            thumbBG = #colorLiteral(red: 0.5882352941, green: 0.6078431373, blue: 0.6470588235, alpha: 1)
        }
        if thumbTxt == nil {
            thumbTxt = ""
        }
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(true)

    }
    
    // MARK: - Bar Button Pressed
    @IBAction func barButtonPressed(_ sender: UIBarButtonItem) {
        if sender.isEqual(self.btnDone) {
            if let editWallet = editWallet {
                // Update mode: only the wallet name and thumbnail are editable
                // on this shared screen; balances/currencies stay untouched.
                if let thumbBG = thumbBG,
                   let thumbTxt = thumbTxt,
                   let walletName = walletName {
                    if self.cdHelper.updateWalletInfo(editWallet, name: walletName, thumbText: thumbTxt, thumbBackground: thumbBG) {
                        self.dismiss(animated: true) {
                            self.prevDelegate?.reloadTable()
                        }
                    } else {
                        showAlert(title: NSLocalizedString("Unable to update wallet", comment: "Wallet update failed alert"))
                    }
                } else {
                    showAlert(title: NSLocalizedString("Unable to update wallet", comment: "Wallet update failed alert"))
                }
                return
            }
            
            // Unwrapping the optional value
            if let thumbBG = thumbBG,
               let thumbTxt = thumbTxt,
               let walletName = walletName,
               let baseCurrency = baseCurrency,
               let baseCash = baseCash {
                guard !isSaving else { return }
                isSaving = true
                defer { isSaving = false }
                if !goingOverseas {
                    originCurrency = nil
                    originCash = nil
                    moneyChangedDate = nil
                }
                if !planningUseCC {
                    ccLimit = nil
                    ccCurrency = nil
                }
                let didCreate = self.cdHelper.createNewWallet(thumbBackground: thumbBG, thumbText: thumbTxt, name: walletName, baseCurrency: baseCurrency, baseCash: baseCash, originCurrency: self.originCurrency, originCash: self.originCash, moneyChangedDate: self.moneyChangedDate, ccCurrency: self.ccCurrency, ccLimit: self.ccLimit)
                if didCreate {
                    self.dismiss(animated: true) {
                        self.walletCollections.tableView.reloadData()
                    }
                } else {
                    showAlert(title: NSLocalizedString("Unable to create new wallet", comment: "Wallet creation failed alert"), message: NSLocalizedString("Your details weren't saved. Please review the values and try again.", comment: "Wallet creation failed message"))
                }
            } else {
                showAlert()
            }
            
        } else {
            self.dismiss(animated: true)
        }
    }

    func showAlert(title: String = NSLocalizedString("Unable to create new wallet", comment: "Wallet creation failed alert"), message: String = NSLocalizedString("Please check all of the required fields", comment: "Missing wallet field validation")) {
        let alertView = UIAlertController(title: title, message: message, preferredStyle: .alert)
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
            let cell = tableView.dequeueReusableCell(withIdentifier: "NewWalletHeader", for: indexPath) as! NewWalletHeaderCell

            // Configure the cell...
            cell.newWalletView = self
            cell.headerDelegate = self
            // Populate the shared form from its current state (seeded from the
            // edited wallet in update mode) so name/emoji are always visible.
            cell.tfWalletName.text = walletName
            cell.lblThumbnail.text = thumbTxt
            cell.bgThumbnail.backgroundColor = thumbBG
            cell.accessibilityIdentifier = "NewWalletHeader"
            cell.tfWalletName.accessibilityIdentifier = "WalletNameField"
            cell.lblThumbnail.accessibilityIdentifier = "WalletThumbnailText"

            return cell
        case 1:
            let cell = tableView.dequeueReusableCell(withIdentifier: "SwitchRow", for: indexPath) as! SwitchCell

            // Configure the cell...
            cell.switchEnum = .goingOverseas
            cell.newWalletView = self
            cell.switchConfig.accessibilityIdentifier = "GoingOverseasSwitch"
            return cell
        case 2:
            let cell = tableView.dequeueReusableCell(withIdentifier: "CurrencyAmountInput", for: indexPath) as! AmountMoneyCell

            // Configure the cell...
            cell.enumWallet = .cash
            cell.amountDelegate = self
            cell.accessibilityIdentifier = "WalletCashSection"
            cell.tfAmount.accessibilityIdentifier = "WalletCashAmountField"
            cell.tfCurrency.accessibilityIdentifier = "WalletCashCurrencyField"
            cell.prefillDefaultCurrency(resolvedSettings?.profile.homeCurrency?.code)

            return cell
        case 3:
            let cell = tableView.dequeueReusableCell(withIdentifier: "CashExchangedDate", for: indexPath) as! DateTimePickerCell
            cell.category = .dateExchanged
            
            return cell
        case 4:
            let cell = tableView.dequeueReusableCell(withIdentifier: "GoingOverseasExchangeRow", for: indexPath) as! MoneyConversionCell

            // Configure the cell...
            cell.conversionDelegate = self
            cell.accessibilityIdentifier = "WalletConversionSection"
            cell.originCurencyTF.accessibilityIdentifier = "WalletOriginCurrencyField"
            cell.targetCurrencyTF.accessibilityIdentifier = "WalletTargetCurrencyField"
            cell.originAmountTF.accessibilityIdentifier = "WalletOriginAmountField"
            cell.targetAmountTF.accessibilityIdentifier = "WalletTargetAmountField"
            cell.originRateTF.accessibilityIdentifier = "WalletOriginRateField"
            cell.targetRateTF.accessibilityIdentifier = "WalletTargetRateField"
            cell.prefillDefaultCurrency(resolvedSettings?.profile.homeCurrency?.code)

            return cell
        case 5:
            let cell = tableView.dequeueReusableCell(withIdentifier: "SwitchRow", for: indexPath) as! SwitchCell

            // Configure the cell...
            cell.switchEnum = .planUseCC
            cell.newWalletView = self
            cell.switchConfig.accessibilityIdentifier = "PlanCreditCardSwitch"
            return cell
        case 6:
            let cell = tableView.dequeueReusableCell(withIdentifier: "CurrencyAmountInput", for: indexPath) as! AmountMoneyCell

            // Configure the cell...
            cell.enumWallet = .cc
            cell.amountDelegate = self
            cell.accessibilityIdentifier = "WalletCCSection"
            cell.tfAmount.accessibilityIdentifier = "WalletCCLimitField"
            cell.tfCurrency.accessibilityIdentifier = "WalletCCCurrencyField"
            cell.prefillDefaultCurrency(resolvedSettings?.profile.homeCurrency?.code)

            return cell
        default:
            let cell = tableView.dequeueReusableCell(withIdentifier: "CurrencyAmountInput", for: indexPath)

            // Configure the cell...

            return cell
            
        }
    }
    
    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        switch indexPath.row {
        case 0:
            return 200.0
        case 2:
            return goingOverseas ? 0.1 : 85.0
        case 3:
            // Date Picker
//            return goingOverseas ? 57 : 0.0
            return 0
        case 4:
            return goingOverseas ? 225 : 0.1
        case 6:
            return planningUseCC ? 85.0 : 0.1
        default:
            return 53.0
        }

    }
    
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
    }
    
    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        return UIView(frame: CGRect(x: 0, y: 0, width: 150, height: CGFloat.leastNormalMagnitude))
    }
    
    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return CGFloat.leastNonzeroMagnitude
    }
    
    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return CGFloat.leastNonzeroMagnitude
    }
    
    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
        switch segue.identifier {
        case "changeImage":
            let dest = segue.destination as! UINavigationController
            let thumb = dest.viewControllers[0] as! WalletThumbnailController
            thumb.newWalletView = self
            thumb.bgColor = thumbBG
            thumb.thumb = thumbTxt ?? ""
        default:
            AppLog.ui.error("Unhandled wallet form segue")
        }
    }
    
    func changeThumb(thumb: String, bg: UIColor) {
        thumbTxt = thumb
        thumbBG = bg
        // Update the header only when it is on screen; the cell is repopulated
        // from the state above in cellForRowAt after any reload.
        if let firstRow = headerCell() {
            firstRow.bgThumbnail.backgroundColor = bg
            firstRow.lblThumbnail.text = thumb
        }
    }
    
    private func headerCell() -> NewWalletHeaderCell? {
        return tableView.cellForRow(at: IndexPath(row: 0, section: 0)) as? NewWalletHeaderCell
    }

}

// MARK: - Extension for Delegate Methods

extension NewWalletController: NewWalletHeaderDelegate, AmountMoneyDelegate, MoneyConversionDelegate {
    
    // Getting the conversion data
    func moneyConversionStack(baseCurrency: String?, baseAmount: Double?, originCurrency: String?, originAmount: Double?) {
        self.baseCurrency = baseCurrency
        self.baseCash = baseAmount
        self.originCurrency = originCurrency
        self.originCash = originAmount
    }
    
    func sendData(_ walletStatus: WalletStatusType, currencyCode: String?, amount: Double?) {
        switch walletStatus {
        case .cash:
            baseCurrency = currencyCode!
            baseCash = amount ?? nil

        case .cc:
            ccCurrency = currencyCode!
            ccLimit = amount ?? nil
        }
    }
    
    func passWalletName(walletName name: String?) {
        self.walletName = name
    }
    
}
