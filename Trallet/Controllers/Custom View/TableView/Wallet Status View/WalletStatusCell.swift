//
//  WalletStatusCell.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import UIKit

enum WalletStatusType: String {
    case cash = "Cash"
    case cc = "Credit Card"

    /// Localized display name. `rawValue` stays the persisted legacy identifier.
    var displayName: String {
        switch self {
        case .cash:
            return NSLocalizedString("Cash", comment: "Wallet type: cash")
        case .cc:
            return NSLocalizedString("Credit Card", comment: "Wallet type: credit card")
        }
    }
}

class WalletStatusCell: UITableViewCell {
    var nf: NumberFormatter! {
        didSet {
            nf.numberStyle = .decimal
            nf.minimumFractionDigits = 2
            nf.maximumFractionDigits = 2
        }
    }
    
    // Wallet status type
    var enumWalletStat: WalletStatusType! {
        didSet {
            walletType.text = enumWalletStat.displayName
            switch enumWalletStat {
            case .cash:
                balanceOrExpenseCC.text = NSLocalizedString("Balance", comment: "Cash wallet balance label")
                exchangeCCTitleLabel.text = NSLocalizedString("Amount of cash exchanged", comment: "Converted home-currency amount label")
            case .cc:
                balanceOrExpenseCC.text = NSLocalizedString("Total Expense", comment: "Credit-card total expense label")
                exchangeCCTitleLabel.text = NSLocalizedString("Transaction Limit", comment: "Credit-card transaction limit label")
                totalHeight.constant = 0
            default:
                AppLog.ui.error("Unhandled wallet status type")
            }
        }
    }
    
    // CD Object
    var cdWallet: Wallet! {
        didSet {
            switch enumWalletStat {
            case .cash:
                // Show balance and conversion currency base
                baseCurrencyBalanceLabel.text = nf.string(from: NSNumber(value: cdWallet.walletBaseBalance))
                baseCurrencyLabel.text = cdWallet.walletBaseCurrency
                
                if let homeCurrency = cdWallet.walletOriginCurrency {
                    homeCurrencyLabel.text = homeCurrency
                    homeCurrencyBalanceLabel.text = nf.string(from: NSNumber(value: cdWallet.walletOriginConvertionCash))
                } else {
                    exchangedLimitHeight.constant = 0
                }
                
                totalIncomeLabel.text = "\(cdWallet.walletBaseCurrency!) \(nf.string(from: NSNumber(value: cdWallet.walletCashTotalIncome))!)"
                totalExpenseLabel.text = "\(cdWallet.walletBaseCurrency!) \(nf.string(from: NSNumber(value: cdWallet.walletCashTotalExpense))!)"
            case .cc:
                // Show balance and conversion currency base
                baseCurrencyBalanceLabel.text = nf.string(from: NSNumber(value: cdWallet.walletCreditCardExpense))
                baseCurrencyLabel.text = cdWallet.walletBaseCurrency
                
                // A limit recorded in a different currency is reference
                // information only; remaining limits are never calculated.
                if let ccCurrency = cdWallet.walletCreditCardCurrency,
                   ccCurrency != cdWallet.walletBaseCurrency {
                    exchangeCCTitleLabel.text = NSLocalizedString("Transaction Limit (reference)", comment: "Credit-card limit in another currency")
                } else {
                    exchangeCCTitleLabel.text = NSLocalizedString("Transaction Limit", comment: "Credit-card transaction limit label")
                }
                
                if let ccCurrency = cdWallet.walletCreditCardCurrency {
                    homeCurrencyLabel.text = ccCurrency
                    homeCurrencyBalanceLabel.text = nf.string(from: NSNumber(value: cdWallet.walletCreditCardLimit))
                } else {
                    exchangedLimitHeight.constant = 0
                }
            case .none:
                break
            }
            
        }
    }
    
    @IBOutlet weak var walletType: UILabel!
    @IBOutlet weak var cardBackground: UIView!
    
    // Balance or Expense Using CC
    @IBOutlet weak var balanceOrExpenseCC: UILabel!
    @IBOutlet weak var baseCurrencyLabel: UILabel!
    @IBOutlet weak var baseCurrencyBalanceLabel: UILabel!
    
    // Amount of cash exchanged or CC Limit
    @IBOutlet weak var amountExchangeCCLimitView: UIView!
    @IBOutlet weak var exchangeCCTitleLabel: UILabel!
    @IBOutlet weak var homeCurrencyLabel: UILabel!
    @IBOutlet weak var homeCurrencyBalanceLabel: UILabel!
    @IBOutlet weak var exchangedLimitHeight: NSLayoutConstraint!
    
    // Total Income and Expenses View (Hide this on CC)
    @IBOutlet weak var totalStackView: UIStackView!
    @IBOutlet weak var totalIncomeLabel: UILabel!
    @IBOutlet weak var totalExpenseLabel: UILabel!
    @IBOutlet weak var totalHeight: NSLayoutConstraint!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        cardBackground.layer.cornerRadius = 8.0
        cardBackground.layer.masksToBounds = true;
        baseCurrencyBalanceLabel.accessibilityIdentifier = "WalletStatusBalance"
        totalIncomeLabel.accessibilityIdentifier = "WalletStatusTotalIncome"
        totalExpenseLabel.accessibilityIdentifier = "WalletStatusTotalExpense"
        homeCurrencyBalanceLabel.accessibilityIdentifier = "WalletStatusHomeAmount"
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }

}
