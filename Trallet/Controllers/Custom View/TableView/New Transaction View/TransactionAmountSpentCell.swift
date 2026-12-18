//
//  TransactionAmountSpentCell.swift
//  Trallet
//
//  Created by Nicholas on 03/05/21.
//

import UIKit

class TransactionAmountSpentCell: UITableViewCell {
    @IBOutlet weak var lblTitle: UILabel!
    @IBOutlet weak var lblCurrency: UILabel!
    @IBOutlet weak var txtFieldAmount: UITextField!

    private var currency: CurrencyMetadata?

    var cdWallet: Wallet! {
        didSet {
            currency = cdWallet.walletBaseCurrency.flatMap(CurrencyMetadata.init)
            lblCurrency.text = cdWallet.walletBaseCurrency ?? "---"
            AppTypography.apply(lblCurrency, style: .subheadline, weight: .semibold)
            txtFieldAmount.accessibilityLabel = String(
                format: NSLocalizedString("Amount in %@", comment: "Transaction amount field accessibility label"),
                cdWallet.walletBaseCurrency ?? ""
            )
        }
    }

    var delegate: TransactionAmountDelegate?

    override func awakeFromNib() {
        super.awakeFromNib()
        txtFieldAmount.delegate = self
        txtFieldAmount.keyboardType = .decimalPad
        txtFieldAmount.addTarget(self, action: #selector(TransactionAmountSpentCell.textFieldDidChange(_:)), for: .editingChanged)
        lblTitle.text = NSLocalizedString("Amount", comment: "Transaction amount field label")
        AppTypography.apply(lblTitle, style: .body, weight: .semibold)
        txtFieldAmount.accessibilityLabel = NSLocalizedString("Amount", comment: "Transaction amount field accessibility label")
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
    }

    /// Pre-fills the field from an exact amount using the current locale.
    func prefill(_ money: Money?) {
        guard let money = money else {
            txtFieldAmount.text = nil
            return
        }
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = Int(money.currency.scale)
        txtFieldAmount.text = formatter.string(from: NSDecimalNumber(decimal: money.majorUnits))
    }

    @objc func textFieldDidChange(_ textField: UITextField) {
        let text = textField.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let currency = currency else {
            delegate?.transactionAmount(text: text, money: nil)
            return
        }
        guard let text = text, !text.isEmpty else {
            textField.textColor = AppColors.primaryTextUIColor
            delegate?.transactionAmount(text: nil, money: nil)
            return
        }
        do {
            let money = try Money.parse(text, currency: currency, locale: .current)
            let isUsable = money.minorUnits > 0
            textField.textColor = isUsable ? AppColors.primaryTextUIColor : AppColors.expenseTextUIColor
            delegate?.transactionAmount(text: text, money: isUsable ? money : nil)
        } catch {
            textField.textColor = AppColors.expenseTextUIColor
            delegate?.transactionAmount(text: text, money: nil)
        }
    }
}

extension TransactionAmountSpentCell: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - Amount Spent Delegate
protocol TransactionAmountDelegate {
    /// The raw text is retained for draft preservation; `money` is nil when the
    /// input is invalid, non-positive or has excess fractional precision.
    func transactionAmount(text: String?, money: Money?)
}
