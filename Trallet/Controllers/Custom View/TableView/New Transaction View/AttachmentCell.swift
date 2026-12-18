//
//  AttachmentCell.swift
//  Trallet
//
//  Created by Nicholas on 03/05/21.
//

import PhotosUI
import UIKit

class AttachmentCell: UITableViewCell {
    @IBOutlet weak var btnAddImages: UIButton!
    @IBOutlet weak var imgCollectionView: UICollectionView!
    
    var relatedView: NewTransactionController? {
        didSet {
            delegate = relatedView
        }
    }
    var delegate: AttachmentCellDelegate?
    
    @IBOutlet weak var imgPickerHeight: NSLayoutConstraint!
    
    var imagePicker = UIImagePickerController()
    var imgArray: [UIImage]? = [UIImage]() {
        didSet {
            imgCollectionView?.reloadData()
        }
    }
    private var lastLayoutWidth: CGFloat = 0

    override func awakeFromNib() {
        super.awakeFromNib()
        // Let the square tile size follow the available width in every pose.
        imgPickerHeight.isActive = false
        let aspect = imgCollectionView.heightAnchor.constraint(equalTo: imgCollectionView.widthAnchor, multiplier: 0.25)
        aspect.priority = .defaultHigh
        aspect.isActive = true

        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.sectionInset = UIEdgeInsets(top: 1, left: 1, bottom: 1, right: 1)
        layout.minimumInteritemSpacing = 1
        layout.minimumLineSpacing = 1

        imagePicker.delegate = self
        imgCollectionView.delegate = self
        imgCollectionView.dataSource = self
        imgCollectionView.collectionViewLayout = layout
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = imgCollectionView.bounds.width
        guard width > 0, abs(width - lastLayoutWidth) > 0.5 else { return }
        lastLayoutWidth = width
        imgCollectionView.collectionViewLayout.invalidateLayout()
    }

    @IBAction func btnAddPressed(_ sender: UIButton) {
        let actionSheet = UIAlertController(title: NSLocalizedString("Add images from", comment: "Receipt source sheet title"), message: nil, preferredStyle: .actionSheet)
        actionSheet.addAction(UIAlertAction(title: NSLocalizedString("Gallery", comment: "Photo library receipt source"), style: .default) { action in
            // PHPicker: no photo-library permission prompt is required.
            var configuration = PHPickerConfiguration(photoLibrary: .shared())
            configuration.filter = .images
            configuration.selectionLimit = 0
            let picker = PHPickerViewController(configuration: configuration)
            picker.delegate = self
            self.relatedView?.present(picker, animated: true, completion: nil)
        })
        actionSheet.addAction(UIAlertAction(title: NSLocalizedString("Camera", comment: "Camera receipt source"), style: .default) { action in
            // Open the camera
            self.imagePicker.sourceType = .camera
            self.relatedView?.present(self.imagePicker, animated: true, completion: nil)
        })
        actionSheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        if let popover = actionSheet.popoverPresentationController {
            popover.sourceView = sender
            popover.sourceRect = sender.bounds
        }
        relatedView?.present(actionSheet, animated: true)
    }
}

extension AttachmentCell: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }

        let remaining = max(0, CoreDataLedgerRepository.maximumAttachmentsPerTransaction - (imgArray?.count ?? 0))
        guard remaining > 0 else {
            reportAttachmentLimit()
            return
        }
        let acceptedResults = Array(results.prefix(remaining))

        var loaded = [UIImage?](repeating: nil, count: acceptedResults.count)
        let group = DispatchGroup()
        let lock = NSLock()
        for (index, result) in acceptedResults.enumerated() {
            group.enter()
            result.itemProvider.loadObject(ofClass: UIImage.self) { object, _ in
                lock.lock()
                loaded[index] = object as? UIImage
                lock.unlock()
                group.leave()
            }
        }
        group.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            let images = loaded.compactMap { $0 }
            self.imgArray?.append(contentsOf: images)
            self.delegate?.sendAttachments(self.imgArray)
            self.imgCollectionView.reloadData()
            self.relatedView?.tableView.beginUpdates()
            self.relatedView?.tableView.endUpdates()
            if results.count > acceptedResults.count {
                self.reportAttachmentLimit()
            }
        }
    }

    private func reportAttachmentLimit() {
        let alert = UIAlertController(
            title: NSLocalizedString("Attachment Limit", comment: "Receipt limit alert title"),
            message: String(format: NSLocalizedString("You can add up to %ld receipts per transaction.", comment: "Receipt limit alert message"), CoreDataLedgerRepository.maximumAttachmentsPerTransaction),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
        relatedView?.present(alert, animated: true)
    }
}

// Delegate Methods
extension AttachmentCell: UICollectionViewDelegate, UICollectionViewDelegateFlowLayout, UICollectionViewDataSource, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
    
    // MARK: - Image Picker Controller Delegate Method
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        if let image = info[.editedImage] as? UIImage {
            imgArray?.append(image)
            delegate?.sendAttachments(imgArray)
        } else if let image = info[.originalImage] as? UIImage {
            imgArray?.append(image)
            delegate?.sendAttachments(imgArray)
        }
        imagePicker.dismiss(animated: true) {
            self.imgCollectionView.reloadData()
            self.relatedView?.tableView.beginUpdates()
            self.relatedView?.tableView.endUpdates()
        }
    }
    
    // MARK: - Collection View Delegate
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let side = max(0, floor(collectionView.bounds.height - 2))
        return CGSize(width: side, height: side)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        // The empty state
        if imgArray?.count == 0 {
            collectionView.setEmptyView(text: NSLocalizedString("No Images Chosen", comment: "Empty receipt picker state"))
        } else {
            collectionView.restore()
        }
        
        return imgArray?.count ?? 0
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ImageCell", for: indexPath) as! ImageCell
        cell.imgView.image = imgArray?[indexPath.row]
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        
        // Show an alert reminding if sure to delete
        let actionDelete = UIAlertController(title: NSLocalizedString("Remove Attachment", comment: "Remove receipt confirmation title"), message: NSLocalizedString("Are you sure you want to remove this picture?", comment: "Remove receipt confirmation message"), preferredStyle: .alert)
        actionDelete.addAction(UIAlertAction(title: NSLocalizedString("Remove", comment: "Remove receipt action"), style: .destructive) { alertRemove in
            self.imgArray?.remove(at: indexPath.row)
            self.imgCollectionView.reloadData()
        })
        actionDelete.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        self.relatedView?.present(actionDelete, animated: true)
    }
}

protocol AttachmentCellDelegate {
    func sendAttachments(_ images: [UIImage]?)
}

class ImageCell: UICollectionViewCell {
    @IBOutlet weak var borderView: UIView!
    @IBOutlet weak var imgView: UIImageView!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        borderView.layer.borderWidth = 1
        borderView.layer.cornerRadius = 8
        borderView.layer.borderColor =  UIColor(named: "AccentColor")?.cgColor
    }
}
