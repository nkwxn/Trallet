//
//  SceneDelegate.swift
//  Trallet
//
//  Created by Nicholas on 28/04/21.
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        let window = UIWindow(windowScene: windowScene)
        let backgroundColor = UIColor(named: "BackgroundColor")

        window.backgroundColor = backgroundColor
        self.window = window
        window.makeKeyAndVisible()

        showRoot(in: window)
    }

    private func showRoot(in window: UIWindow) {
        let state = (UIApplication.shared.delegate as? AppDelegate)?.storageState ?? .unavailable(.unknown)

        let content: UIViewController
        if state.isReady {
            let hostingController = UIHostingController(rootView: TabContainerView())
            hostingController.view.backgroundColor = UIColor(named: "BackgroundColor")
            content = hostingController
        } else {
            content = recoveryViewController(for: state)
        }

        window.rootViewController = SplashViewController { [weak window] in
            window?.rootViewController = content
        }
    }

    private func recoveryViewController(for state: StorageState) -> UIViewController {
        let view = StorageRecoveryView(state: state) { [weak self] in
            _ = (UIApplication.shared.delegate as? AppDelegate)?.retryStorage()
            guard let self = self, let window = self.window else { return }
            self.showRoot(in: window)
        }
        let hostingController = UIHostingController(rootView: view)
        hostingController.view.backgroundColor = UIColor(named: "BackgroundColor")
        return hostingController
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Restart any tasks that were paused while the scene was inactive.
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Sent when the scene will move from an active to an inactive state.
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Undo changes made on entering the background.
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Save changes in the application's managed object context when the
        // application transitions to the background.
        (UIApplication.shared.delegate as? AppDelegate)?.saveContext()
    }
}
