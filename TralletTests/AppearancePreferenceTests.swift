import UIKit
import SwiftUI
import XCTest
@testable import Trallet

@MainActor
final class AppearancePreferenceTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var observedSchemes: [ColorScheme] = []

    override func setUp() {
        super.setUp()
        suiteName = "com.trallet.tests.appearance.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        observedSchemes = []
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    // MARK: - Mapping

    func testAppearanceMapsToUserInterfaceStyle() {
        XCTAssertEqual(AppearancePreference.system.uiUserInterfaceStyle, .unspecified)
        XCTAssertEqual(AppearancePreference.light.uiUserInterfaceStyle, .light)
        XCTAssertEqual(AppearancePreference.dark.uiUserInterfaceStyle, .dark)
    }

    func testAppearancePreferencePersistsThroughService() {
        let service = SettingsService(defaults: defaults)
        service.setAppearance(.dark)

        let relaunched = SettingsService(defaults: defaults)
        XCTAssertEqual(relaunched.profile.appearance, .dark)
        XCTAssertEqual(relaunched.profile.appearance.uiUserInterfaceStyle, .dark)
    }

    // MARK: - Shared window mechanism

    private final class TraitProbeViewController: UIViewController {
        var scheme: UIUserInterfaceStyle { traitCollection.userInterfaceStyle }
        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
        }
    }

    private struct ColorSchemeProbe: View {
        @Environment(\.colorScheme) private var colorScheme
        let onSchemeChange: (ColorScheme) -> Void

        var body: some View {
            Color.clear
                .onAppear { onSchemeChange(colorScheme) }
                .onChange(of: colorScheme) { _, newValue in
                    onSchemeChange(newValue)
                }
        }
    }

    private func spin() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }

    private func embed(_ child: UIViewController, in parent: UIViewController) {
        parent.addChild(child)
        child.view.frame = parent.view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        parent.view.addSubview(child.view)
        child.didMove(toParent: parent)
    }

    func testWindowStyleChangeUpdatesUIKitAndSwiftUITraitsImmediately() throws {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            throw XCTSkip("Hosted tests require a connected UIWindowScene")
        }

        let window = UIWindow(windowScene: scene)
        let root = UIViewController()
        let hosting = UIHostingController(rootView: ColorSchemeProbe { [weak self] scheme in
            self?.observedSchemes.append(scheme)
        })
        let probe = TraitProbeViewController()
        embed(hosting, in: root)
        embed(probe, in: root)
        window.rootViewController = root
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }

        let service = SettingsService(defaults: defaults)
        // Same wiring as SceneDelegate: the window is the single appearance owner.
        service.observe(owner: self) { [weak window] profile in
            window?.overrideUserInterfaceStyle = profile.appearance.uiUserInterfaceStyle
        }
        window.overrideUserInterfaceStyle = service.profile.appearance.uiUserInterfaceStyle
        spin()

        service.setAppearance(.dark)
        spin()
        XCTAssertEqual(window.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(root.traitCollection.userInterfaceStyle, .dark)
        XCTAssertEqual(hosting.traitCollection.userInterfaceStyle, .dark)
        XCTAssertEqual(probe.scheme, .dark)
        XCTAssertEqual(observedSchemes.last, .dark)

        service.setAppearance(.light)
        spin()
        XCTAssertEqual(window.overrideUserInterfaceStyle, .light)
        XCTAssertEqual(root.traitCollection.userInterfaceStyle, .light)
        XCTAssertEqual(hosting.traitCollection.userInterfaceStyle, .light)
        XCTAssertEqual(probe.scheme, .light)
        XCTAssertEqual(observedSchemes.last, .light)

        // Returning to System restores the window's inherited trait.
        service.setAppearance(.system)
        spin()
        XCTAssertEqual(window.overrideUserInterfaceStyle, .unspecified)
        let expected: ColorScheme = (window.traitCollection.userInterfaceStyle == .dark) ? ColorScheme.dark : ColorScheme.light
        XCTAssertEqual(probe.scheme, window.traitCollection.userInterfaceStyle)
        XCTAssertEqual(observedSchemes.last, expected)
    }
}
