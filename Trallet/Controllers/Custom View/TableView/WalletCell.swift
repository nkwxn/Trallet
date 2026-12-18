//
//  WalletCell.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import UIKit

class WalletCell: UITableViewCell {
    // Input core data object
    var cdWallet: Wallet! {
        didSet {
            thumbnailBG.backgroundColor = cdWallet.walletThumbBG as? UIColor
            circleThumbnailLabel.text = cdWallet.walletThumb

            let isArchived = cdWallet.archivedAt != nil
            walletName.text = isArchived
                ? String(format: NSLocalizedString("%@ (Archived)", comment: "Wallet name with archived suffix"), cdWallet.walletName ?? "")
                : cdWallet.walletName
            walletName.textColor = isArchived ? AppColors.secondaryTextUIColor : AppColors.primaryTextUIColor
            AppTypography.apply(walletName, style: .body, weight: .semibold)

            let currencyCode = cdWallet.walletBaseCurrency ?? ""
            if let currency = currencyCode.isEmpty ? nil : CurrencyMetadata(code: currencyCode) {
                walletBalance.text = AppMoneyAdapter.format(
                    legacyAmount: cdWallet.walletBaseBalance,
                    currency: currency
                )
            } else {
                walletBalance.text = currencyCode
            }
            AppTypography.apply(walletBalance, style: .title3, weight: .semibold, monospacedDigits: true)

            circleThumbnailLabel.accessibilityLabel = isArchived
                ? NSLocalizedString("Archived wallet thumbnail", comment: "Accessibility label for archived wallet icon")
                : NSLocalizedString("Wallet thumbnail", comment: "Accessibility label for wallet icon")
        }
    }

    // Card
    @IBOutlet weak var cardBackground: UIView!

    // Thumb
    @IBOutlet weak var thumbnailBG: CircleThumbnailView!
    @IBOutlet weak var circleThumbnailLabel: UILabel!

    // Informations
    @IBOutlet weak var walletName: UILabel!
    @IBOutlet weak var walletBalance: UILabel!

    override func awakeFromNib() {
        super.awakeFromNib()
        cardBackground.layer.cornerRadius = AppRadius.card
        cardBackground.layer.masksToBounds = true
        AppTypography.apply(walletName, style: .body, weight: .semibold)
        AppTypography.apply(walletBalance, style: .title3, weight: .semibold, monospacedDigits: true)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        walletName.text = nil
        walletBalance.text = nil
        circleThumbnailLabel.text = nil
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }
}
