//
//  SwitchCell.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit

enum SwitchOption {
    case goingOverseas
    case planUseCC
}

class SwitchCell: UITableViewCell {
    var newWalletView: NewWalletController!
    var switchEnum: SwitchOption! {
        didSet {
            switch switchEnum {
            case .goingOverseas:
                lblTitle.text = NSLocalizedString("Going Overseas?", comment: "New wallet toggle: overseas currencies")
            case .planUseCC:
                lblTitle.text = NSLocalizedString("Planning to use Credit Card?", comment: "New wallet toggle: credit card")
            default:
                lblTitle.text = NSLocalizedString("Unidentifiable", comment: "Fallback for an unknown wallet toggle")
            }
        }
    }
    
    @IBOutlet weak var lblTitle: UILabel!
    @IBOutlet weak var switchConfig: UISwitch!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }

    @IBAction func switchValueChanged(_ sender: UISwitch) {
        // Identify which enum and change bool value

        switch switchEnum {
        case .goingOverseas:
            newWalletView.goingOverseas = sender.isOn
        case .planUseCC:
            newWalletView.planningUseCC = sender.isOn
        case .none:
            AppLog.ui.error("Unhandled wallet switch type")
        }
        
        // Reload the TableView
        newWalletView.tableView.beginUpdates()
        newWalletView.tableView.endUpdates()
    }
}
