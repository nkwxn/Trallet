//
//  SplashViewController.swift
//  Trallet
//
//  Static brand moment shown immediately after launch: the app icon symbol
//  with the "trallet" wordmark, on the brand background. It hands control to
//  the app's main interface after a short pause with a crossfade.
//

import UIKit

final class SplashViewController: UIViewController {

    private let completion: () -> Void
    private let displayDuration: TimeInterval
    private var hasFinished = false

    init(displayDuration: TimeInterval = 0.9, completion: @escaping () -> Void) {
        self.displayDuration = displayDuration
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "BackgroundColor")
        buildContent()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        scheduleFinish()
    }

    private func buildContent() {
        let logoView = UIImageView(image: UIImage(named: "SplashScreenIcon"))
        logoView.contentMode = .scaleAspectFit
        logoView.isAccessibilityElement = false
        logoView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logoView.widthAnchor.constraint(equalToConstant: 180),
            logoView.heightAnchor.constraint(equalToConstant: 140),
        ])

        let wordmark = UILabel()
        wordmark.text = "trallet"
        wordmark.font = .systemFont(ofSize: 34, weight: .semibold)
        wordmark.textColor = UIColor(named: "AccentColor")
        wordmark.textAlignment = .center
        wordmark.adjustsFontForContentSizeCategory = true
        wordmark.isAccessibilityElement = true
        wordmark.accessibilityLabel = "Trallet"
        wordmark.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [logoView, wordmark])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -32),
        ])
    }

    private func scheduleFinish() {
        DispatchQueue.main.asyncAfter(deadline: .now() + displayDuration) { [weak self] in
            self?.finish()
        }
    }

    private func finish() {
        guard !hasFinished else { return }
        hasFinished = true
        let transition = { self.completion() }
        if let window = view.window, !UIAccessibility.isReduceMotionEnabled {
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: transition)
        } else {
            transition()
        }
    }
}
