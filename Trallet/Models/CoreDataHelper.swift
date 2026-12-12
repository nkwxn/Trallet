//
//  CoreDataHelper.swift
//  Trallet
//
//  Created by Nicholas on 30/04/21.
//

import Foundation
import UIKit
import CoreData
import MapKit

class CoreDataHelper {
    
    // MARK: - Variables (Context and Arrays)
    
    static let openingBalanceCategory = "Opening Balance"
    
    let context: NSManagedObjectContext
    
    // Array of Wallets and Transactions
    var walletsArray = [Wallet]()
    var transactionsArray = [Transaction]()
    
    // DateFormatter to record if this created at the same day
    var dateFormat = DateFormatter()
    var today = Date()
    
    init(context: NSManagedObjectContext) {
        self.context = context
        load()
        dateFormat.dateStyle = .full
        dateFormat.timeStyle = .none
    }
    
    convenience init() {
        let context = (UIApplication.shared.delegate as! AppDelegate).persistentContainer.viewContext
        self.init(context: context)
    }
    
    deinit {
        print("CoreDataHelper is not used anymore")
    }
    
    // MARK: - CREATE Methods for Wallet
    
    // Base: Mata uang yang akan digunakan dalam pencatatan transaksi
    // Origin: Mata uang yang akan digunakan sebagai dasar conversion rate
    func createNewWallet(thumbBackground: UIColor, thumbText: String, name: String, baseCurrency: String, baseCash: Double, originCurrency: String? = nil, originCash: Double? = nil, moneyChangedDate: Date? = nil, ccCurrency: String? = nil, ccLimit: Double? = nil) {
        let creationDate = Date()
        
        // Initializing new wallet
        let newWallet = Wallet(context: context)
        newWallet.walletThumbBG = thumbBackground
        newWallet.walletThumb = thumbText
        newWallet.walletName = name
        newWallet.walletCreationDate = creationDate
        newWallet.walletBaseCurrency = baseCurrency
        newWallet.walletBaseBalance = baseCash
        
        if let originCash = originCash,
           let originCurrency = originCurrency {
            newWallet.walletOriginCurrency = originCurrency
            newWallet.walletOriginConvertionCash = originCash
        }
        
        if let ccCurrency = ccCurrency,
           let ccLimit = ccLimit {
            newWallet.walletCreditCardCurrency = ccCurrency
            newWallet.walletCreditCardLimit = ccLimit
        }
        
        walletsArray.append(newWallet)
        
        // For opening balance (money on a wallet)
        let openingBalanceTransaction = Transaction(context: context)
        openingBalanceTransaction.parentWallet = newWallet
        openingBalanceTransaction.transCategory = "Opening Balance"
        openingBalanceTransaction.transType = TransactionType.income.rawValue
        openingBalanceTransaction.transDateTime = creationDate
        openingBalanceTransaction.transAmount = baseCash
        
        transactionsArray.append(openingBalanceTransaction)
        
        if !save() {
            walletsArray.removeAll { $0 === newWallet }
            transactionsArray.removeAll { $0 === openingBalanceTransaction }
        }
    }
    
    // MARK: - READ Methods for Wallet
    func getSpecificWallet(at index: Int) -> Wallet {
        return walletsArray[index]
    }
    
    func getSpecificWallet(matching objectID: NSManagedObjectID) -> Wallet? {
        return walletsArray.first { $0.objectID == objectID }
    }
    
    // MARK: - UPDATE Methods for Wallet
    /// Updates wallet metadata (name and thumbnail) in one save, identified by
    /// the managed object itself. Returns false and rolls back on save failure.
    /// Balances and currencies are intentionally not touched here.
    @discardableResult
    func updateWalletInfo(_ wallet: Wallet, name: String, thumbText: String, thumbBackground: UIColor) -> Bool {
        wallet.walletName = name
        wallet.walletThumb = thumbText
        wallet.walletThumbBG = thumbBackground
        return save()
    }
    
    // MARK: - DELETE Methods for Wallet
    func deleteWallet(at index: Int) {
        // Delete the transaction relates to the wallet
        deleteTransaction(for: walletsArray[index])
        
        // Delete the wallet and done
        context.delete(walletsArray[index])
        walletsArray.remove(at: index)
        save()
    }
    
    // MARK: - CREATE Methods for Transaction
    func createTransaction(_ wallet: Wallet, for type: TransactionType, category: String, date transactionDate: Date, amount: Double, paymentMethod method: WalletStatusType, location: MKMapItem? = nil, note: String? = nil, attachments: [UIImage]? = nil) {
        let newTransaction = Transaction(context: context)
        
        // Mandatory fields
        newTransaction.transType = String(type.rawValue)
        newTransaction.transCategory = category
        newTransaction.transDateTime = transactionDate
        newTransaction.parentWallet = wallet
        newTransaction.transAmount = amount
        
        newTransaction.transNotes = note
        
        if type == .expense {
            newTransaction.transPaymentMethod = method.rawValue
        } else {
            newTransaction.transPaymentMethod = nil
        }
        
        if let attachments = attachments {
            newTransaction.transAttachments = attachments as NSObject
        }
        
        if let location = location {
            newTransaction.transLocationItem = location
            newTransaction.transLocationKeyword = location.name
        }
        
        transactionsArray.append(newTransaction)
        
        do {
            try reconcileWalletTotals(for: wallet)
        } catch {
            context.rollback()
            transactionsArray.removeAll { $0 === newTransaction }
            return
        }
        
        if !save() {
            transactionsArray.removeAll { $0 === newTransaction }
        }
    }
    
    // MARK: - READ Methods for Transaction
    // Sort and return array
    func getTransactionsHeader(for wallet: Wallet) -> [Date] {
        var header = [Date]()
        
        // Looping the original transaction header
        transactionsArray.sort { left, right in
            guard let leftDate = left.transDateTime else { return true }
            guard let rightDate = right.transDateTime else { return true }
            return leftDate < rightDate
        }
        
        for tran in transactionsArray {
            guard let safeParent = tran.parentWallet else { return header }
            if safeParent.isEqual(wallet) {
                guard let dateTime = tran.transDateTime else { return header }
                
                if let lastIndex = header.last {
                    if dateFormat.string(from: lastIndex) != dateFormat.string(from: dateTime) {
                        header.append(dateTime)
                    }
                } else {
                    header.append(dateTime)
                }
            }
        }
        return header
    }
    
    func readAllTransactions(for wallet: Wallet) -> [[Transaction]]  {
        var transaction = [[Transaction]]()
        
        // Looping the original transaction header
        transactionsArray.sort { left, right in
            guard let leftDate = left.transDateTime else { return true }
            guard let rightDate = right.transDateTime else { return true }
            return leftDate < rightDate
        }
        
        var tranDaily = [Transaction]()
        let transactionHeader = self.getTransactionsHeader(for: wallet)
        var currentDateIndex = 0
        
        for tran in transactionsArray {
            if wallet.isEqual(tran.parentWallet) {
                if let tranDate = tran.transDateTime {
                    if dateFormat.string(from: transactionHeader[currentDateIndex]) == dateFormat.string(from: tranDate) {
                        tranDaily.append(tran)
                    } else {
                        transaction.append(tranDaily)
                        currentDateIndex += 1
                        tranDaily.removeAll()
                        tranDaily.append(tran)
                    }
                }
            }
        }
        
        transaction.append(tranDaily)
        
        return transaction
    }
    
    // MARK: - UPDATE Methods for Transaction
    @discardableResult
    func updateTransaction(for transaction: Transaction, on wallet: Wallet, type: TransactionType, category: String, date transactionDate: Date, amount: Double, paymentMethod method: WalletStatusType, location: MKMapItem? = nil, note: String? = nil, attachments: [UIImage]? = nil) -> Bool {
        guard transaction.parentWallet == wallet else { return false }
        guard transaction.transCategory != Self.openingBalanceCategory else { return false }
        guard amount > 0 else { return false }
        
        transaction.transType = type.rawValue
        transaction.transCategory = category
        transaction.transDateTime = transactionDate
        transaction.transAmount = amount
        transaction.transPaymentMethod = type == .expense ? method.rawValue : nil
        transaction.transLocationItem = location
        transaction.transLocationKeyword = location?.name
        transaction.transNotes = note
        if let attachments = attachments {
            transaction.transAttachments = attachments as NSObject
        }
        
        do {
            try reconcileWalletTotals(for: wallet)
        } catch {
            context.rollback()
            return false
        }
        
        return save()
    }
    
    private func reconcileWalletTotals(for wallet: Wallet) throws {
        let transactionRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        transactionRequest.predicate = NSPredicate(format: "parentWallet == %@", wallet)
        let walletTransactions = try context.fetch(transactionRequest)
        
        var cashBalance = 0.0
        var cashIncome = 0.0
        var cashExpense = 0.0
        var creditCardExpense = 0.0
        
        for transaction in walletTransactions {
            let amount = transaction.transAmount
            if transaction.transType == TransactionType.income.rawValue {
                cashBalance += amount
                if transaction.transCategory != Self.openingBalanceCategory {
                    cashIncome += amount
                }
            } else if transaction.transPaymentMethod == WalletStatusType.cc.rawValue {
                creditCardExpense += amount
            } else {
                cashExpense += amount
                cashBalance -= amount
            }
        }
        
        wallet.walletBaseBalance = cashBalance
        wallet.walletCashTotalIncome = cashIncome
        wallet.walletCashTotalExpense = cashExpense
        wallet.walletCreditCardExpense = creditCardExpense
    }
    
    // MARK: - DELETE Methods for Transaction
    func deleteTransaction(for wallet: Wallet) {
        let transactionRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        
        let predicate = NSPredicate(format: "parentWallet.walletName MATCHES %@", wallet.walletName!)
        
        transactionRequest.predicate = predicate

        var sortedTransactions = [Transaction]()
        
        do {
            sortedTransactions = try context.fetch(transactionRequest)
        } catch {
            print("Error fetching data from context \(error)")
        }
        
        for transaction in sortedTransactions {
            guard let parentWallet = transaction.parentWallet else { return }
            if parentWallet.isEqual(wallet) {
                context.delete(sortedTransactions.last!)
                sortedTransactions.removeLast()
            }
        }
        
        save()
        
        load()
    }
    
    // MARK: - Load all data to array of Subjects and Schedules
    func load() {
        let transactionRequest: NSFetchRequest<Transaction> = Transaction.fetchRequest()
        let walletRequest: NSFetchRequest<Wallet> = Wallet.fetchRequest()
        do {
            walletsArray = try context.fetch(walletRequest)
            transactionsArray = try context.fetch(transactionRequest)
        } catch {
            print("Error fetching data from context \(error)")
        }
    }
    
    // MARK: - Save datas after performing CRUD methods.
    
    @discardableResult
    func save() -> Bool {
        guard context.hasChanges else { return true }
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            return false
        }
    }
}
