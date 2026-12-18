//
//  FloatingAddButton.swift
//  Trallet
//
//  Native floating "Add Transaction" button. On iOS 26+ it renders with the
//  system liquid-glass effect tinted with the brand accent; older versions get
//  the accessible brand-filled fallback. No third-party components.
//

import UIKit

final class FloatingAddButton: UIView {
    static let diameter: CGFloat = 56
    static let edgeInset: CGFloat = 16

    /// Invoked on a successful tap.
    var onTap: (() -> Void)?

    private let button = UIButton(type: .system)

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: Self.diameter, height: Self.diameter))
        translatesAutoresizingMaskIntoConstraints = false
        clipsToBounds = true
        layer.cornerRadius = Self.diameter / 2
        layer.cornerCurve = .continuous
        isAccessibilityElement = false
        configureButton()
        configureAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: Self.diameter, height: Self.diameter)
    }

    private func configureButton() {
        let symbol = UIImage.SymbolConfiguration(pointSize: 24, weight: .semibold)
        button.setImage(UIImage(systemName: "plus", withConfiguration: symbol), for: .normal)
        button.tintColor = AppColors.onActionFillUIColor
        button.backgroundColor = .clear
        button.accessibilityIdentifier = "AddTransactionButton"
        button.accessibilityLabel = NSLocalizedString("Add Transaction", comment: "Floating add-transaction button accessibility label")
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)

        addSubview(button)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: leadingAnchor),
            button.trailingAnchor.constraint(equalTo: trailingAnchor),
            button.topAnchor.constraint(equalTo: topAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    private func configureAppearance() {
        guard #available(iOS 26.0, *) else {
            // iOS 18–25: accessible brand fill so the control stays legible
            // over any scrolled content.
            backgroundColor = AppColors.actionFillUIColor
            layer.shadowColor = UIColor.black.cgColor
            layer.shadowOpacity = 0.18
            layer.shadowOffset = CGSize(width: 0, height: 4)
            layer.shadowRadius = 12
            return
        }

        let glassEffect = UIGlassEffect(style: .regular)
        glassEffect.isInteractive = true
        glassEffect.tintColor = AppColors.accentUIColor
        let glass = UIVisualEffectView(effect: glassEffect)
        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.clipsToBounds = true
        glass.layer.cornerRadius = Self.diameter / 2
        glass.layer.cornerCurve = .continuous

        // The glass view must sit behind the interactive button.
        insertSubview(glass, belowSubview: button)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: trailingAnchor),
            glass.topAnchor.constraint(equalTo: topAnchor),
            glass.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        glass.contentView.isUserInteractionEnabled = false
    }

    @objc private func handleTap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onTap?()
    }

    /// Keeps the control out of the accessibility tree and touch handling when
    /// the wallet becomes archived/read-only.
    override var isHidden: Bool {
        didSet {
            accessibilityElementsHidden = isHidden
        }
    }
}
