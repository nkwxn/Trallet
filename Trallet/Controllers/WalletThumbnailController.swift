//
//  WalletThumbnailController.swift
//  Trallet
//
//  Created by Nicholas on 29/04/21.
//

import UIKit

class WalletThumbnailController: UIViewController {
    // Previous page
    var newWalletView: NewWalletController!
    var thumb: String!
    var bgColor: UIColor!
    
    // Bar Button Item
    @IBOutlet weak var barBtnDone: UIBarButtonItem!
    
    @IBOutlet weak var circleThumb: CircleThumbnailView!
    @IBOutlet weak var scInputType: UISegmentedControl!
    @IBOutlet weak var backgroundChoiceStack: UIStackView!
    @IBOutlet weak var tfIcon: UITextField!
    
    // BG Color for setting text
    @IBOutlet weak var btnGray: CircularButton!
    @IBOutlet weak var btnPink: CircularButton!
    @IBOutlet weak var btnRed: CircularButton!
    @IBOutlet weak var btnOrange: CircularButton!
    @IBOutlet weak var btnYellow: CircularButton!
    @IBOutlet weak var btnBlue: CircularButton!
    @IBOutlet weak var btnPurple: CircularButton!
    @IBOutlet weak var btnGreen: CircularButton!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Do any additional setup after loading the view.
        circleThumb.backgroundColor = bgColor
        tfIcon.text = thumb
        enableTextEmoji(true)
        tfIcon.becomeFirstResponder()
        tfIcon.delegate = self
    }
    
    @IBAction func backgroundChosen(_ sender: UIButton) {
        circleThumb.backgroundColor = sender.backgroundColor
    }
    
    func enableTextEmoji(_ isEnabled: Bool) {
        backgroundChoiceStack.isHidden = isEnabled
        tfIcon.isEnabled = isEnabled
        
        let arrButtons = [btnGray, btnRed, btnPink, btnOrange, btnYellow, btnGreen, btnBlue, btnPurple]
        for btn in arrButtons {
            btn?.setTitle(tfIcon.text, for: .normal)
        }
    }
    
    @IBAction func settingChanged(_ sender: UISegmentedControl) {
        print(sender.selectedSegmentIndex)
        switch sender.selectedSegmentIndex {
        case 0:
            enableTextEmoji(true)
            tfIcon.becomeFirstResponder()
        case 1:
            enableTextEmoji(false)
        default:
            print("Segment not identified")
        }
    }
    
    @IBAction func onClickBarBtn(_ sender: UIBarButtonItem) {
        self.dismiss(animated: true) {
            if sender.isEqual(self.barBtnDone) {
                // Background dan thumbnail akan dikembalikan ke halaman sebelumnya
                self.newWalletView.changeThumb(thumb: self.tfIcon.text!, bg: self.circleThumb.backgroundColor!)
                self.newWalletView.thumbBG = self.circleThumb.backgroundColor!
                self.newWalletView.thumbTxt = self.tfIcon.text!
            }
        }
    }
}

/// Pure validation for the wallet icon text field: the icon is either exactly
/// one emoji or up to two non-emoji characters, never a mix. Kept free of
/// UIKit input state so the rule is unit testable.
enum WalletIconInput {
    
    /// Returns the text the field should end up with when `replacement` is
    /// applied at `range`, or `nil` when the edit must be rejected.
    ///
    /// A valid new icon typed while an emoji icon is already set replaces the
    /// old one. That keeps the legacy "swap the icon" intent of the previous
    /// `removeLast()` strip, which corrupted UIKit's pending edit by mutating
    /// `textField.text` mid-callback (the stale UTF-16 `range` no longer matched
    /// the mutated string, so emoji input was dropped).
    static func acceptedIcon(currentText: String, range: NSRange, replacement: String) -> String? {
        let updatedText = (currentText as NSString).replacingCharacters(in: range, with: replacement)
        if isValidIcon(updatedText) {
            return updatedText
        }
        if currentText.containsEmoji, isValidIcon(replacement) {
            return replacement
        }
        return nil
    }
    
    static func isValidIcon(_ text: String) -> Bool {
        if text.isEmpty {
            return true
        }
        if text.containsEmoji {
            return text.isSingleEmoji
        }
        return text.count <= 2
    }
}

extension WalletThumbnailController: UITextFieldDelegate {
    
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        let currentText = textField.text ?? ""
        guard let acceptedIcon = WalletIconInput.acceptedIcon(currentText: currentText, range: range, replacement: string) else {
            return false
        }
        
        let updatedText = (currentText as NSString).replacingCharacters(in: range, with: string)
        if acceptedIcon == updatedText {
            // Let UIKit apply the edit itself. Never mutate `textField.text`
            // while returning true: UIKit would replay the pending edit at the
            // original UTF-16 range against the mutated string and drop it.
            return true
        }
        
        // Replacement semantics (new icon swapped for the old one): cancel
        // UIKit's pending edit and assign the accepted icon directly.
        textField.text = acceptedIcon
        return false
    }
}

extension Character {
    /// A simple emoji is one scalar and presented to the user as an Emoji
    var isSimpleEmoji: Bool {
        guard let firstScalar = unicodeScalars.first else { return false }
        return firstScalar.properties.isEmoji && firstScalar.value > 0x238C
    }

    /// Checks if the scalars will be merged into an emoji
    var isCombinedIntoEmoji: Bool { unicodeScalars.count > 1 && unicodeScalars.first?.properties.isEmoji ?? false }

    var isEmoji: Bool { isSimpleEmoji || isCombinedIntoEmoji }
}

extension String {
    var isSingleEmoji: Bool { count == 1 && containsEmoji }

    var containsEmoji: Bool { contains { $0.isEmoji } }

    var containsOnlyEmoji: Bool { !isEmpty && !contains { !$0.isEmoji } }

    var emojiString: String { emojis.map { String($0) }.reduce("", +) }

    var emojis: [Character] { filter { $0.isEmoji } }

    var emojiScalars: [UnicodeScalar] { filter { $0.isEmoji }.flatMap { $0.unicodeScalars } }
}
