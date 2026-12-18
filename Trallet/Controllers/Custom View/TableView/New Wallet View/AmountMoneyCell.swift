//
//  AmountMoneyCell.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import UIKit

class AmountMoneyCell: UITableViewCell {
    private var didPrefillDefaultCurrency = false
    
    var enumWallet: WalletStatusType! {
        didSet {
            switch enumWallet {
            case .cash:
                title.text = NSLocalizedString("Amount of Cash", comment: "New cash wallet opening amount label")
            case .cc:
                title.text = NSLocalizedString("Credit Card Limit", comment: "New card wallet limit label")
            default:
                AppLog.ui.error("Unhandled money cell type")
            }
        }
    }
    
    var amountDelegate: AmountMoneyDelegate?
    
    @IBOutlet weak var title: UILabel!
    @IBOutlet weak var tfAmount: OrangeBorderTextField!
    @IBOutlet weak var tfCurrency: OrangeBorderTextField!
    
    var currencyPicker = CurrencyPicker()
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        currencyPicker.delegate = currencyPicker as UIPickerViewDelegate
        currencyPicker.dataSource = currencyPicker as UIPickerViewDataSource
        currencyPicker.currencyDelegate = self
        
        tfCurrency.inputView = currencyPicker
        tfCurrency.delegate = self
        tfAmount.delegate = self
        
        
        tfCurrency.orangeBorder()
        tfAmount.orangeBorder()
        
        tfAmount.addTarget(self, action: #selector(AmountMoneyCell.textChanged(_:)), for: .editingChanged)
    }

    /// Applies the Profile default home currency once per cell instance. The
    /// preference itself is owned by SettingsService; this only prefills the form.
    func prefillDefaultCurrency(_ code: String?) {
        guard !didPrefillDefaultCurrency else { return }
        didPrefillDefaultCurrency = true
        guard let code = code else { return }
        tfCurrency.text = code
    }

    @objc func textChanged(_ textField: UITextField) {
        amountDelegate?.sendData(enumWallet, currencyCode: tfCurrency.text, amount: parsedAmount())
    }

    /// Parses the entered amount with the current locale and currency scale
    /// (e.g. "1.234,56" for IDR on an Indonesian device) before handing the
    /// legacy Double bridge to the existing wallet model.
    private func parsedAmount() -> Double? {
        guard let code = tfCurrency.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              let currency = CurrencyMetadata(code: code),
              let text = tfAmount.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty,
              let money = try? Money.parse(text, currency: currency, locale: .current) else {
            return nil
        }
        return NSDecimalNumber(decimal: money.majorUnits).doubleValue
    }
}

protocol AmountMoneyDelegate {
    func sendData(_ walletStatus: WalletStatusType, currencyCode: String?, amount: Double?)
}

// MARK: - Currency Picker Delegate to set text on a field used
extension AmountMoneyCell: CurrencyPickerDelegate, UITextFieldDelegate {
    func pickerDidSelectRow(selected currencyCode: String) {
        tfCurrency.text = currencyCode
    }
    
    func textFieldDidEndEditing(_ textField: UITextField, reason: UITextField.DidEndEditingReason) {
        amountDelegate?.sendData(enumWallet, currencyCode: tfCurrency.text, amount: parsedAmount())
    }
}
