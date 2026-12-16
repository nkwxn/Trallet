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
            walletName.text = isArchived ? "\(cdWallet.walletName ?? "") (Archived)" : cdWallet.walletName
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
                ? "Archived wallet thumbnail"
                : "Wallet thumbnail"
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
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }
}
