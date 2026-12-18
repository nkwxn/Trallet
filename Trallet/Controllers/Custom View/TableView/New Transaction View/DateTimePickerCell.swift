//
//  DateTimePickerCell.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit

enum DateTimeCategory: String {
    case dateExchanged = "Cash exchanged on"
    case dateTimeTransaction = "Date & Time"

    var displayName: String {
        switch self {
        case .dateExchanged:
            return NSLocalizedString("Cash exchanged on", comment: "Date picker label for FX conversion date")
        case .dateTimeTransaction:
            return NSLocalizedString("Date & Time", comment: "Transaction date and time picker label")
        }
    }
}

class DateTimePickerCell: UITableViewCell {
    var relatedView: UITableViewController!
    
    var category: DateTimeCategory! {
        didSet {
            titleLabel.text = category.displayName
        }
    }

    var pickerDelegate: DateTimeCategoryDelegate?
    
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var datePicker: UIDatePicker!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        titleLabel.setContentHuggingPriority(UILayoutPriority.defaultHigh, for: .horizontal)
        datePicker.setContentHuggingPriority(UILayoutPriority.defaultLow, for: .horizontal)
        pickerDelegate?.fetchDateTime(datePicker.date)
        datePicker.semanticContentAttribute = .forceRightToLeft
        datePicker.subviews.first?.semanticContentAttribute = .forceRightToLeft
    }
    
    @IBAction func dateValueChanged(_ sender: UIDatePicker) {

        pickerDelegate?.fetchDateTime(sender.date)
    }

}

// MARK: - DatePicker Delegate Method
protocol DateTimeCategoryDelegate {
    func fetchDateTime(_ dateTime: Date)
}
