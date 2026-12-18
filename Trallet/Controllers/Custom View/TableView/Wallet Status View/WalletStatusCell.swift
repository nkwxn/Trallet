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
                totalsHidden = false
            case .cc:
                balanceOrExpenseCC.text = NSLocalizedString("Total Expense", comment: "Credit-card total expense label")
                exchangeCCTitleLabel.text = NSLocalizedString("Transaction Limit", comment: "Credit-card transaction limit label")
                totalsHidden = true
                updateAccessibilityLayout()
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
                    exchangeLimitHidden = false
                } else {
                    exchangeLimitHidden = true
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
                    exchangeLimitHidden = false
                } else {
                    exchangeLimitHidden = true
                }
            case .none:
                break
            }
            updateAccessibilityLayout()
        }
    }

    private var exchangeLimitHidden = false
    private var totalsHidden = false
    private var didAwake = false

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            updateAccessibilityLayout()
        }
    }

    private func configureLabelsForWrapping() {
        let labels: [UILabel] = [
            walletType,
            balanceOrExpenseCC,
            baseCurrencyLabel,
            baseCurrencyBalanceLabel,
            exchangeCCTitleLabel,
            homeCurrencyLabel,
            homeCurrencyBalanceLabel,
            totalIncomeLabel,
            totalExpenseLabel
        ]
        for label in labels {
            label.numberOfLines = 0
            label.lineBreakMode = .byWordWrapping
        }
        for currencyLabel in [baseCurrencyLabel, homeCurrencyLabel] {
            currencyLabel?.setContentHuggingPriority(.required, for: .horizontal)
            currencyLabel?.setContentCompressionResistancePriority(.required, for: .horizontal)
            currencyLabel?.constraints
                .filter { $0.firstAttribute == .width }
                .forEach { $0.isActive = false }
        }
        let baseTrailing = baseCurrencyBalanceLabel.trailingAnchor.constraint(
            lessThanOrEqualTo: cardBackground.trailingAnchor,
            constant: -8
        )
        baseTrailing.priority = .required
        baseTrailing.isActive = true
        let exchangedTrailing = homeCurrencyBalanceLabel.trailingAnchor.constraint(
            lessThanOrEqualTo: amountExchangeCCLimitView.trailingAnchor,
            constant: -8
        )
        exchangedTrailing.priority = .required
        exchangedTrailing.isActive = true
    }

    private func updateAccessibilityLayout() {
        guard didAwake else { return }
        let accessibilitySizes = traitCollection.preferredContentSizeCategory.isAccessibilityCategory

        amountExchangeCCLimitView.isHidden = exchangeLimitHidden
        if exchangeLimitHidden {
            exchangedLimitHeight.isActive = true
            exchangedLimitHeight.constant = 0
        } else if accessibilitySizes {
            // Let the labels' intrinsic height drive the card at AX sizes.
            exchangedLimitHeight.isActive = false
        } else {
            exchangedLimitHeight.isActive = true
            exchangedLimitHeight.constant = 48
        }

        totalStackView.isHidden = totalsHidden
        if totalsHidden {
            totalHeight.isActive = true
            totalHeight.constant = 0
        } else if accessibilitySizes {
            totalHeight.isActive = false
            totalStackView.axis = .vertical
            totalStackView.alignment = .fill
            totalStackView.distribution = .fill
            totalStackView.spacing = 12
        } else {
            totalHeight.isActive = true
            totalHeight.constant = 50
            totalStackView.axis = .horizontal
            totalStackView.alignment = .center
            totalStackView.distribution = .fillProportionally
            totalStackView.spacing = 20
        }

        updateBalanceText(accessibilitySizes: accessibilitySizes)
    }

    /// At accessibility sizes the separate currency code and amount cannot fit
    /// side by side on narrow foldable widths. Combine them so the space gives
    /// UILabel a wrap opportunity instead of clipping the trailing digits.
    private func updateBalanceText(accessibilitySizes: Bool) {
        guard didAwake, let nf = nf, let wallet = cdWallet else { return }
        let baseCode = wallet.walletBaseCurrency ?? ""
        let balanceValue: Double
        switch enumWalletStat {
        case .cash:
            balanceValue = wallet.walletBaseBalance
        case .cc:
            balanceValue = wallet.walletCreditCardExpense
        case .none:
            return
        }
        let balanceNumber = nf.string(from: NSNumber(value: balanceValue)) ?? ""

        let exchangeCode: String?
        let exchangeValue: Double?
        switch enumWalletStat {
        case .cash:
            exchangeCode = wallet.walletOriginCurrency
            exchangeValue = wallet.walletOriginConvertionCash
        case .cc:
            exchangeCode = wallet.walletCreditCardCurrency
            exchangeValue = wallet.walletCreditCardLimit
        case .none:
            exchangeCode = nil
            exchangeValue = nil
        }
        let exchangeNumber = exchangeValue.flatMap { nf.string(from: NSNumber(value: $0)) } ?? ""

        if accessibilitySizes {
            baseCurrencyLabel.text = ""
            baseCurrencyBalanceLabel.text = baseCode.isEmpty ? balanceNumber : "\(baseCode) \(balanceNumber)"
            if let exchangeCode = exchangeCode, !exchangeCode.isEmpty {
                homeCurrencyLabel.text = ""
                homeCurrencyBalanceLabel.text = "\(exchangeCode) \(exchangeNumber)"
            } else {
                homeCurrencyLabel.text = ""
                homeCurrencyBalanceLabel.text = exchangeNumber
            }
        } else {
            baseCurrencyLabel.text = baseCode
            baseCurrencyBalanceLabel.text = balanceNumber
            if let exchangeCode = exchangeCode {
                homeCurrencyLabel.text = exchangeCode
                homeCurrencyBalanceLabel.text = exchangeNumber
            } else {
                homeCurrencyLabel.text = nil
                homeCurrencyBalanceLabel.text = exchangeNumber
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
    @IBOutlet var exchangedLimitHeight: NSLayoutConstraint!
    
    // Total Income and Expenses View (Hide this on CC)
    @IBOutlet weak var totalStackView: UIStackView!
    @IBOutlet weak var totalIncomeLabel: UILabel!
    @IBOutlet weak var totalExpenseLabel: UILabel!
    @IBOutlet var totalHeight: NSLayoutConstraint!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        cardBackground.layer.cornerRadius = 8.0
        cardBackground.layer.masksToBounds = true;
        baseCurrencyBalanceLabel.accessibilityIdentifier = "WalletStatusBalance"
        totalIncomeLabel.accessibilityIdentifier = "WalletStatusTotalIncome"
        totalExpenseLabel.accessibilityIdentifier = "WalletStatusTotalExpense"
        homeCurrencyBalanceLabel.accessibilityIdentifier = "WalletStatusHomeAmount"
        didAwake = true
        configureLabelsForWrapping()
        updateAccessibilityLayout()
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }

}
