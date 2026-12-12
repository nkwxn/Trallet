//
//  MoneyConversionCell.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import UIKit

class MoneyConversionCell: UITableViewCell {
    // TODO: Input Core Data Stack and Load User Default on first field
    var defaults = UserDefaults.standard
    var conversionDelegate: MoneyConversionDelegate?
    
    @IBOutlet weak var originCurencyTF: OrangeBorderTextField!
    @IBOutlet weak var targetCurrencyTF: OrangeBorderTextField!
    @IBOutlet weak var originAmountTF: OrangeBorderTextField!
    @IBOutlet weak var targetAmountTF: OrangeBorderTextField!
    
    @IBOutlet weak var originCurrencyLabel: UILabel!
    @IBOutlet weak var targetCurrencyLabel: UILabel!
    @IBOutlet weak var originRateTF: OrangeBorderTextField!
    @IBOutlet weak var targetRateTF: OrangeBorderTextField!
    
    var currencyPicker = CurrencyPicker()
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        currencyPicker.delegate = currencyPicker
        currencyPicker.dataSource = currencyPicker
        currencyPicker.currencyDelegate = self
        
        originCurencyTF.inputView = currencyPicker
        targetCurrencyTF.inputView = currencyPicker
        
        originRateTF.delegate = self
        targetRateTF.delegate = self
//        originCurencyTF.delegate = self
        originAmountTF.delegate = self
//        targetCurrencyTF.delegate = self
        targetAmountTF.delegate = self
        
        originCurencyTF.text = defaults.string(forKey: "homeCurrency")
        
        originCurrencyLabel.text = defaults.string(forKey: "homeCurrency")
        
        originRateTF.orangeBorder()
        originAmountTF.orangeBorder()
        targetRateTF.orangeBorder()
        targetAmountTF.orangeBorder()
        originCurencyTF.orangeBorder()
        targetCurrencyTF.orangeBorder()
        
        originAmountTF.addTarget(self, action: #selector(textChanged(_:)), for: .editingChanged)
        targetAmountTF.addTarget(self, action: #selector(textChanged(_:)), for: .editingChanged)
        originRateTF.addTarget(self, action: #selector(textChanged(_:)), for: .editingChanged)
        targetRateTF.addTarget(self, action: #selector(textChanged(_:)), for: .editingChanged)
    }
    
    @objc func textChanged(_ textField: UITextField) {
        guard var text = textField.text else { return }
        if text.contains(",") {
            text.removeLast()
            textField.text = "\(text)."
        }
        
        guard let originRate = Double(originRateTF.text ?? "") else { return }
        guard let targetRate = Double(targetRateTF.text ?? "") else { return }
        if textField == originAmountTF {
            if let originAmount = Double(self.originAmountTF.text ?? "") {
                let targetAmount = originAmount * (targetRate / originRate)
                self.targetAmountTF.text = String(format: "%.2f", targetAmount)
            }
        } else if textField == targetAmountTF {
            if let targetAmount = Double(self.targetAmountTF.text ?? "") {
                let originAmount = targetAmount * (originRate / targetRate)
                self.originAmountTF.text = String(format: "%.2f", originAmount)
            }
        } else { // Ini kalo rate origin atau target on
            if let originAmount = Double(self.originAmountTF.text ?? "") {
                let targetAmount = originAmount * (targetRate / originRate)
                self.targetAmountTF.text = String(format: "%.2f", targetAmount)
            } else if let targetAmount = Double(self.targetAmountTF.text ?? "") {
                let originAmount = targetAmount * (originRate / targetRate)
                self.originAmountTF.text = String(format: "%.2f", originAmount)
            }
        }
        
        conversionDelegate?.moneyConversionStack(baseCurrency: targetCurrencyTF.text, baseAmount: Double(targetAmountTF.text ?? ""), originCurrency: originCurencyTF.text, originAmount: Double(originAmountTF.text ?? ""))
    }
}

protocol MoneyConversionDelegate {
    func moneyConversionStack(baseCurrency: String?, baseAmount: Double?, originCurrency: String?, originAmount: Double?)
}

extension MoneyConversionCell: CurrencyPickerDelegate, UITextFieldDelegate {
    func pickerDidSelectRow(selected currencyCode: String) {
        // Pass the data
        if self.originCurencyTF.isEditing {
            originCurencyTF.text = currencyCode
            originCurrencyLabel.text = currencyCode.count == 0 ? "---" : currencyCode
            defaults.set(currencyCode, forKey: "homeCurrency")
        } else if self.targetCurrencyTF.isEditing {
            targetCurrencyTF.text = currencyCode
            targetCurrencyLabel.text = currencyCode.count == 0 ? "---" : currencyCode
        }
        
        // Exchange rates are entered manually (offline-first). No network access
        // from a presentation component; live rates remain deferred.
        if self.originCurencyTF.text == "" || self.targetCurrencyTF.text == "" {
            // Empty the text field
            originRateTF.text = ""
            targetRateTF.text = ""
        }
        self.conversionDelegate?.moneyConversionStack(baseCurrency: self.targetCurrencyTF.text, baseAmount: Double(self.targetAmountTF.text ?? ""), originCurrency: self.originCurencyTF.text, originAmount: Double(self.originAmountTF.text ?? ""))
    }
    
    // MARK: - Text Field Delegate
    func textFieldDidEndEditing(_ textField: UITextField, reason: UITextField.DidEndEditingReason) {
        conversionDelegate?.moneyConversionStack(baseCurrency: targetCurrencyTF.text, baseAmount: Double(targetAmountTF.text ?? ""), originCurrency: originCurencyTF.text, originAmount: Double(originAmountTF.text ?? ""))
    }
}
