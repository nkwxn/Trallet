//
//  MoneyConversionCell.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import UIKit

class MoneyConversionCell: UITableViewCell {
    private var didPrefillDefaultCurrency = false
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
    
    /// Applies the Profile default home currency once per cell instance. The
    /// preference itself is owned by SettingsService; this only prefills the form.
    func prefillDefaultCurrency(_ code: String?) {
        guard !didPrefillDefaultCurrency else { return }
        didPrefillDefaultCurrency = true
        guard let code = code else { return }
        originCurencyTF.text = code
        originCurrencyLabel.text = code
    }

    @objc func textChanged(_ textField: UITextField) {
        guard let originRate = rate(from: originRateTF.text),
              let targetRate = rate(from: targetRateTF.text),
              originRate > 0, targetRate > 0 else {
            markRateFieldsValid(false)
            conversionDelegate?.moneyConversionStack(
                baseCurrency: targetCurrencyTF.text,
                baseAmount: nil,
                originCurrency: originCurencyTF.text,
                originAmount: nil
            )
            return
        }
        markRateFieldsValid(true)

        // Rate direction: target (accounting) units per origin (home) unit.
        let ratio = targetRate / originRate

        if textField == originAmountTF,
           let originAmount = amount(from: originAmountTF.text, currencyCode: originCurencyTF.text) {
            let targetAmount = originAmount * ratio
            targetAmountTF.text = formatted(targetAmount, currencyCode: targetCurrencyTF.text)
        } else if textField == targetAmountTF,
                  let targetAmount = amount(from: targetAmountTF.text, currencyCode: targetCurrencyTF.text) {
            let originAmount = targetAmount / ratio
            originAmountTF.text = formatted(originAmount, currencyCode: originCurencyTF.text)
        } else if let originAmount = amount(from: originAmountTF.text, currencyCode: originCurencyTF.text) {
            let targetAmount = originAmount * ratio
            targetAmountTF.text = formatted(targetAmount, currencyCode: targetCurrencyTF.text)
        } else if let targetAmount = amount(from: targetAmountTF.text, currencyCode: targetCurrencyTF.text) {
            let originAmount = targetAmount / ratio
            originAmountTF.text = formatted(originAmount, currencyCode: originCurencyTF.text)
        }

        conversionDelegate?.moneyConversionStack(
            baseCurrency: targetCurrencyTF.text,
            baseAmount: amount(from: targetAmountTF.text, currencyCode: targetCurrencyTF.text)
                .map { NSDecimalNumber(decimal: $0).doubleValue },
            originCurrency: originCurencyTF.text,
            originAmount: amount(from: originAmountTF.text, currencyCode: originCurencyTF.text)
                .map { NSDecimalNumber(decimal: $0).doubleValue }
        )
    }

    // MARK: - Decimal helpers

    /// Parses a currency amount using the current locale and the currency's
    /// fraction digits (e.g. "1.234,56" for IDR on an Indonesian device).
    private func amount(from text: String?, currencyCode: String?) -> Decimal? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        if let code = currencyCode?.trimmingCharacters(in: .whitespacesAndNewlines),
           let currency = CurrencyMetadata(code: code),
           let money = try? Money.parse(text, currency: currency, locale: .current) {
            return money.majorUnits
        }
        return rate(from: text)
    }

    private func rate(from text: String?) -> Decimal? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        if let value = Decimal(string: text, locale: .current) {
            return value
        }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Formats a calculated amount at the currency scale (banker's rounding),
    /// without any binary floating point arithmetic.
    private func formatted(_ value: Decimal, currencyCode: String?) -> String {
        let scale = currencyCode.flatMap(CurrencyMetadata.init)?.scale ?? 2
        let rounded = Money.rounded(value, scale: scale)
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = Int(scale)
        formatter.maximumFractionDigits = Int(scale)
        return formatter.string(from: NSDecimalNumber(decimal: rounded)) ?? NSDecimalNumber(decimal: rounded).stringValue
    }

    private func markRateFieldsValid(_ isValid: Bool) {
        let color: UIColor = isValid ? .label : .systemRed
        originRateTF.textColor = color
        targetRateTF.textColor = color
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
        self.conversionDelegate?.moneyConversionStack(
            baseCurrency: self.targetCurrencyTF.text,
            baseAmount: amount(from: self.targetAmountTF.text, currencyCode: self.targetCurrencyTF.text)
                .map { NSDecimalNumber(decimal: $0).doubleValue },
            originCurrency: self.originCurencyTF.text,
            originAmount: amount(from: self.originAmountTF.text, currencyCode: self.originCurencyTF.text)
                .map { NSDecimalNumber(decimal: $0).doubleValue }
        )
    }
    
    // MARK: - Text Field Delegate
    func textFieldDidEndEditing(_ textField: UITextField, reason: UITextField.DidEndEditingReason) {
        conversionDelegate?.moneyConversionStack(
            baseCurrency: targetCurrencyTF.text,
            baseAmount: amount(from: targetAmountTF.text, currencyCode: targetCurrencyTF.text)
                .map { NSDecimalNumber(decimal: $0).doubleValue },
            originCurrency: originCurencyTF.text,
            originAmount: amount(from: originAmountTF.text, currencyCode: originCurencyTF.text)
                .map { NSDecimalNumber(decimal: $0).doubleValue }
        )
    }
}
