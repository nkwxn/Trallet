//
//  TransactionDetailController.swift
//  Trallet
//
//  Created by Nicholas on 04/05/21.
//

import UIKit
import MapKit

protocol TransactionUpdateDelegate {
    func updateTransactionView(trx: Transaction)
}

class TransactionDetailController: UIViewController {
    @IBOutlet weak var transactionType: UILabel!
    @IBOutlet weak var transactionNotes: UILabel!
    @IBOutlet weak var transactionLocationImage: UIImageView!
    @IBOutlet weak var transactionLocation: UILabel!
    @IBOutlet weak var transLocationMap: MKMapView!
    @IBOutlet weak var mapHeight: NSLayoutConstraint!
    
    @IBOutlet weak var thumbPaymentMethod: UIImageView!
    @IBOutlet weak var txtPaymentMethod: UILabel!
    
    @IBOutlet weak var thumbIncomeExpense: UIImageView!
    @IBOutlet weak var txtPaymentAmount: UILabel!
    
    @IBOutlet weak var attachmentCollectionView: UICollectionView!
    
    var arrImages = [UIImage]()
    
    var cdWallet: Wallet! {
        didSet {
            currencyCode = cdWallet.walletBaseCurrency
        }
    }
    
    var currencyCode: String!
    
    var cdTransaction: Transaction! {
        didSet {
            let migrated = (cdTransaction.attachments as? Set<Attachment> ?? [])
                .sorted { $0.sortOrder < $1.sortOrder }
                .compactMap { $0.content.flatMap(UIImage.init(data:)) }
            arrImages = migrated.isEmpty
                ? (cdTransaction.transAttachments as? [UIImage] ?? [UIImage]())
                : migrated
        }
    }
    
    var coreDataHlp: CoreDataHelper!
    
    var onTransactionUpdated: (() -> Void)?
    private var lastAttachmentLayoutSize: CGSize = .zero

    override func viewDidLoad() {
        super.viewDidLoad()

        // Do any additional setup after loading the view.
        loadData()

        configureDeleteAction()
        
        // Collection View Flow Layout
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.sectionInset = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        layout.minimumInteritemSpacing = 1
        
        // Set collection view layout
        attachmentCollectionView.collectionViewLayout = layout
        attachmentCollectionView.delegate = self
        attachmentCollectionView.dataSource = self
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = attachmentCollectionView.bounds.size
        guard size.width > 0, size != lastAttachmentLayoutSize else { return }
        lastAttachmentLayoutSize = size
        attachmentCollectionView.collectionViewLayout.invalidateLayout()
    }
    
    func loadData() {
        let numberFormat = NumberFormatter()
        numberFormat.numberStyle = .decimal
        numberFormat.minimumFractionDigits = 2
        numberFormat.maximumFractionDigits = 2
//        numberFormat.currencyCode = currencyCode
        
        // Set label for Category and Notes
        transactionType.text = cdTransaction.transCategory
        transactionNotes.text = cdTransaction.transNotes ?? ""
        
        // Transaction Location Text, image and Pinpoint
        transactionLocation.text = cdTransaction.transLocationKeyword ?? ""
        
        // Set the map height to 0 of no keyword
        transLocationMap.removeAnnotations(transLocationMap.annotations)
        let hasKeyword = cdTransaction.transLocationKeyword != nil
        let hasLegacyItem = cdTransaction.transLocationItem != nil
        let hasPrimitiveName = cdTransaction.locationName != nil
        if !hasKeyword && !hasLegacyItem && !hasPrimitiveName {
            transactionLocationImage.image = nil
            mapHeight.constant = 0
        } else {
            // Set the pinpoint
            if let pinpoint = cdTransaction.transLocationItem as? MKMapItem {
                let annotation = LocationAnnotation(object: pinpoint)
                transLocationMap.addAnnotation(annotation)
                
                // Set the map zoom
                let coordinate = pinpoint.placemark.coordinate
                let span = MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                let region = MKCoordinateRegion(center: coordinate, span: span)
                self.transLocationMap.setRegion(region, animated: true)
            } else if cdTransaction.primitiveValue(forKey: "latitude") != nil,
                      cdTransaction.primitiveValue(forKey: "longitude") != nil {
                let coordinate = CLLocationCoordinate2D(
                    latitude: cdTransaction.latitude,
                    longitude: cdTransaction.longitude
                )
                let annotation = MKPointAnnotation()
                annotation.coordinate = coordinate
                annotation.title = cdTransaction.locationName
                transLocationMap.addAnnotation(annotation)
                let span = MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                self.transLocationMap.setRegion(MKCoordinateRegion(center: coordinate, span: span), animated: true)
            }
        }
        
        // Set payment method image and text
        txtPaymentMethod.text = cdTransaction.transPaymentMethod.map(PaymentMethod.localizedDisplayName(forPersisted:)) ?? ""
        txtPaymentMethod.textColor = AppColors.primaryTextUIColor
        switch cdTransaction.transPaymentMethod {
        case "Cash":
            thumbPaymentMethod.image = UIImage(systemName: "dollarsign.circle.fill")
        case "Credit Card":
            thumbPaymentMethod.image = UIImage(systemName: "creditcard.circle.fill")
        default:
            thumbPaymentMethod.image = nil
        }
        
        // Set Payment Amount Text
        txtPaymentAmount.text = "\(currencyCode!) \(numberFormat.string(from: NSNumber(value: cdTransaction.transAmount))!)"
        thumbIncomeExpense.image = cdTransaction.transType == "Income" ? UIImage(systemName: "plus.circle.fill") : UIImage(systemName: "minus.circle.fill")
        thumbIncomeExpense.tintColor = cdTransaction.transType == "Income" ? UIColor.systemGreen : UIColor.systemRed
    }
    
    @IBAction func btnDonePressed(_ sender: Any) {
        self.dismiss(animated: true, completion: nil)
    }

    // MARK: - Delete Transaction

    private func configureDeleteAction() {
        // The protected opening balance entry can never be deleted.
        guard cdTransaction.transCategory != CoreDataHelper.openingBalanceCategory else { return }
        let deleteItem = UIBarButtonItem(title: NSLocalizedString("Delete", comment: "Delete transaction action"), style: .plain, target: self, action: #selector(deleteTapped))
        deleteItem.tintColor = .systemRed
        deleteItem.accessibilityIdentifier = "DeleteTransactionButton"
        toolbarItems = [
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            deleteItem,
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        ]
        navigationController?.setToolbarHidden(false, animated: false)
    }

    @objc private func deleteTapped() {
        let alert = UIAlertController(
            title: NSLocalizedString("Delete Transaction?", comment: "Delete transaction confirmation title"),
            message: NSLocalizedString("This permanently removes the transaction from the wallet.", comment: "Delete transaction confirmation message"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Delete", comment: "Delete transaction action"), style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            guard self.coreDataHlp.deleteTransaction(self.cdTransaction) else {
                let failure = UIAlertController(
                    title: NSLocalizedString("Unable to delete transaction", comment: "Delete transaction failure title"),
                    message: NSLocalizedString("Nothing was removed. Please try again.", comment: "Delete transaction failure message"),
                    preferredStyle: .alert
                )
                failure.addAction(UIAlertAction(title: NSLocalizedString("Okay", comment: "Dismiss alert"), style: .default))
                self.present(failure, animated: true)
                return
            }
            self.onTransactionUpdated?()
            self.dismiss(animated: true, completion: nil)
        })
        present(alert, animated: true)
    }

    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
        if segue.identifier == "editTransaction" {
            let navcon = segue.destination as! UINavigationController
            let newTransView = navcon.viewControllers[0] as! NewTransactionController
            newTransView.cdHelper = coreDataHlp
            newTransView.prevDelegate = self
            newTransView.cdWallet = self.cdWallet
            newTransView.transTBU = self.cdTransaction
            
        } else if segue.identifier == "viewAttachment" {
            // Attachment previewing is handled by the collection view.
        }
    }
}

extension TransactionDetailController: PreviousPageDelegate {
    func reloadTable() {
        updateTransactionView(trx: cdTransaction)
        onTransactionUpdated?()
    }
}

extension TransactionDetailController: TransactionUpdateDelegate {
    func updateTransactionView(trx: Transaction) {
        self.cdTransaction = trx
        self.attachmentCollectionView.reloadData()
        self.loadData()
    }
}

extension TransactionDetailController: UICollectionViewDelegate, UICollectionViewDelegateFlowLayout, UICollectionViewDataSource, UIViewControllerPreviewingDelegate {
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let widthSide = (collectionView.bounds.width - 2) / 3
        let side = max(0, floor(min(widthSide, collectionView.bounds.height)))
        return CGSize(width: side, height: side)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        if arrImages.count == 0 {
            collectionView.setEmptyView(text: NSLocalizedString("No Attachments", comment: "Empty receipt state"))
        } else {
            collectionView.restore()
        }
        return arrImages.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let viewcell = collectionView.dequeueReusableCell(withReuseIdentifier: "imgCell", for: indexPath) as! ImageCell
        viewcell.imgView.image = arrImages[indexPath.row]
        return viewcell
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
    }
    
    // This view controller that showing
    func previewingContext(_ previewingContext: UIViewControllerPreviewing, viewControllerForLocation location: CGPoint) -> UIViewController? {
        let previewView = storyboard?.instantiateViewController(identifier: "attachmentPopUp")
        return previewView
    }
    
    // Final view controller
    func previewingContext(_ previewingContext: UIViewControllerPreviewing, commit viewControllerToCommit: UIViewController) {
    }
}
