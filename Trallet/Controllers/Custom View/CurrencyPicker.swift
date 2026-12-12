//
//  CurrencyPicker.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import UIKit

class CurrencyPicker: UIPickerView, UIPickerViewDataSource, UIPickerViewDelegate {
    
    // MARK: - Currency Dictionary
    // MARK: - Currency Dictionary
    // Single source of truth shared with the financial domain.
    let currencyDict: [String: String] = CurrencyCatalog.displayNames
    
    public var currencyDelegate: CurrencyPickerDelegate? {
        didSet {
            arrCurrency = Array(currencyDict)
            arrCurrency.sort { leftKey, rightKey in
                return leftKey.key < rightKey.key
            }
        }
    }
    
    var arrCurrency: [Dictionary<String, String>.Element]!
    
    func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
        return arrCurrency.count + 1
    }
    
    func numberOfComponents(in pickerView: UIPickerView) -> Int {
        return 1
    }
    
    func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
        switch row {
        case 0:
            return "-- Currency --"
        default:
            return "\(arrCurrency[row-1].key) - \(arrCurrency[row-1].value)"
        }
    }
    
    func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
        if let safeDelegate = currencyDelegate {
            let selectedCode = row == 0 ? "" : arrCurrency[row-1].key 
            safeDelegate.pickerDidSelectRow(selected: selectedCode)
        }
    }
}

protocol CurrencyPickerDelegate {
    func pickerDidSelectRow(selected currencyCode: String)
}
