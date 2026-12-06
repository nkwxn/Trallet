//
//  AppDelegate.swift
//  Trallet
//
//  Created by Nicholas on 28/04/21.
//

import UIKit
import CoreData

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        return true
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }

    // MARK: - Core Data stack

    lazy var persistentContainer: NSPersistentContainer = {
        /*
         The persistent container for the application. This implementation
         creates and returns a container, having loaded the store for the
         application to it. This property is optional since there are legitimate
         error conditions that could cause the creation of the store to fail.
        */
        let container = NSPersistentContainer(name: "Trallet")
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let storePathIndex = arguments.firstIndex(of: "-uitest-store-path"),
           storePathIndex + 1 < arguments.count {
            let storeURL = URL(fileURLWithPath: arguments[storePathIndex + 1])
            let description = NSPersistentStoreDescription(url: storeURL)
            description.type = NSSQLiteStoreType
            container.persistentStoreDescriptions = [description]
        }
        #endif
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
                 
                /*
                 Typical reasons for an error here include:
                 * The parent directory does not exist, cannot be created, or disallows writing.
                 * The persistent store is not accessible, due to permissions or data protection when the device is locked.
                 * The device is out of space.
                 * The store could not be migrated to the current model version.
                 Check the error message to determine what the actual problem was.
                 */
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        })
        #if DEBUG
        seedUITestData(in: container)
        #endif
        return container
    }()
    
    #if DEBUG
    private func seedUITestData(in container: NSPersistentContainer) {
        let arguments = ProcessInfo.processInfo.arguments
        let seedBasic = arguments.contains("-uitest-seed")
        let seedAudit = arguments.contains("-uitest-seed-audit")
        guard seedBasic || seedAudit else { return }
        let context = container.viewContext
        let walletRequest = NSFetchRequest<Wallet>(entityName: "Wallet")
        guard let walletCount = try? context.count(for: walletRequest), walletCount == 0 else { return }
        
        let helper = CoreDataHelper(context: context)
        if seedBasic {
            helper.createNewWallet(thumbBackground: .systemOrange, thumbText: "UI", name: "UITest Trip", baseCurrency: "USD", baseCash: 500)
            guard let wallet = helper.walletsArray.last else { return }
            helper.createTransaction(wallet, for: .expense, category: "Food", date: Date(timeIntervalSince1970: 1_700_000_000), amount: 25, paymentMethod: .cash)
        }
        if seedAudit {
            helper.createNewWallet(thumbBackground: .systemOrange, thumbText: "AU", name: "Audit Trip", baseCurrency: "USD", baseCash: 500)
            guard let wallet = helper.walletsArray.last else { return }
            helper.createTransaction(wallet, for: .expense, category: "Food", date: Date(timeIntervalSince1970: 1_700_000_000), amount: 25, paymentMethod: .cash)
            helper.createTransaction(wallet, for: .expense, category: "Transport", date: Date(timeIntervalSince1970: 1_700_086_400), amount: 10, paymentMethod: .cash)
            helper.createTransaction(wallet, for: .income, category: "Top up", date: Date(timeIntervalSince1970: 1_700_086_400), amount: 100, paymentMethod: .cash)
        }
    }
    #endif

    // MARK: - Core Data Saving support

    func saveContext () {
        let context = persistentContainer.viewContext
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
                let nserror = error as NSError
                fatalError("Unresolved error \(nserror), \(nserror.userInfo)")
            }
        }
    }

}

