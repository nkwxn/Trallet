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
        applyAppearancePreference(to: window)
        observeAppearancePreference()
        window.makeKeyAndVisible()

        showRoot(in: window)
    }

    private var appDelegate: AppDelegate? {
        UIApplication.shared.delegate as? AppDelegate
    }

    /// The window is the one authoritative appearance owner: every UIKit screen,
    /// hosted SwiftUI view, navigation bar, tab bar, alert, sheet and the
    /// in-app splash inherits its trait collection.
    private func applyAppearancePreference(to window: UIWindow) {
        guard let settings = appDelegate?.environment.settings else { return }
        window.overrideUserInterfaceStyle = settings.profile.appearance.uiUserInterfaceStyle
    }

    private func observeAppearancePreference() {
        guard let settings = appDelegate?.environment.settings else { return }
        settings.observe(owner: self) { [weak self] profile in
            self?.window?.overrideUserInterfaceStyle = profile.appearance.uiUserInterfaceStyle
        }
    }

    private func showRoot(in window: UIWindow) {
        let delegate = appDelegate
        let state = delegate?.storageState ?? .unavailable(.unknown)

        let content: UIViewController
        if state.isReady, let environment = delegate?.environment {
            let hostingController = UIHostingController(rootView: TabContainerView(environment: environment))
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
