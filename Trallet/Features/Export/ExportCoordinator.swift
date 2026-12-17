//
//  ExportCoordinator.swift
//  Trallet
//
//  UIKit export interaction: explanation alert, progress sheet, native share
//  sheet and temporary-file cleanup. Generation and cleanup are delegated to
//  the injected WalletExporting service.
//

import SwiftUI
import UIKit

@MainActor
final class ExportCoordinator {
    private let exporter: WalletExporting
    private var progressController: UIHostingController<ExportProgressView>?
    private(set) var isExporting = false
    var onExportStateChanged: (() -> Void)?

    init(exporter: WalletExporting) {
        self.exporter = exporter
    }

    func requestExport(
        from presenter: UIViewController,
        wallet: WalletSnapshot,
        sourceItem: UIBarButtonItem?
    ) {
        guard !isExporting, presenter.presentedViewController == nil else { return }
        let message = "Creates a CSV file for \(wallet.name) with every transaction, including opening balance and top-ups: dates, types, categories, payment methods, amounts, notes, and stored exchange-rate details. Receipt images, locations, coordinates, and other wallets are not included."
        let alert = UIAlertController(
            title: "Export CSV?",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Export CSV", style: .default) { [weak self, weak presenter] _ in
            guard let self = self, let presenter = presenter else { return }
            let start = {
                self.beginExport(
                    from: presenter,
                    walletID: wallet.id,
                    walletName: wallet.name,
                    sourceItem: sourceItem
                )
            }
            if presenter.presentedViewController != nil {
                presenter.dismiss(animated: true, completion: start)
            } else {
                start()
            }
        })
        alert.view.accessibilityIdentifier = "ExportConfirmationAlert"
        presenter.present(alert, animated: true)
    }

    // MARK: - Generation

    private func beginExport(
        from presenter: UIViewController,
        walletID: UUID,
        walletName: String,
        sourceItem: UIBarButtonItem?
    ) {
        guard !isExporting else { return }
        isExporting = true
        onExportStateChanged?()

        let progress = UIHostingController(rootView: ExportProgressView(walletName: walletName))
        progress.modalPresentationStyle = .pageSheet
        progress.isModalInPresentation = true
        progress.view.accessibilityIdentifier = "ExportProgressView"
        if let sheet = progress.sheetPresentationController {
            sheet.detents = [.custom(identifier: .init("ExportProgress")) { _ in 220 }]
            sheet.prefersGrabberVisible = false
        }
        progressController = progress

        presenter.present(progress, animated: true) { [weak self, weak presenter] in
            guard let self = self, let presenter = presenter else { return }
            self.generate(
                from: presenter,
                walletID: walletID,
                sourceItem: sourceItem
            )
        }
    }

    private func generate(
        from presenter: UIViewController,
        walletID: UUID,
        sourceItem: UIBarButtonItem?
    ) {
        Task { [weak self, weak presenter] in
            guard let self = self, let presenter = presenter else { return }
            do {
                let artifact = try await self.exporter.prepareExport(walletID: walletID)
                self.finishGeneration {
                    self.presentShare(
                        artifact: artifact,
                        from: presenter,
                        sourceItem: sourceItem
                    )
                }
            } catch {
                self.finishGeneration {
                    self.presentFailure(error, from: presenter)
                }
            }
        }
    }

    private func finishGeneration(_ completion: @escaping () -> Void) {
        guard let progress = progressController else {
            completion()
            return
        }
        progressController = nil
        progress.dismiss(animated: true) {
            completion()
        }
    }

    // MARK: - Sharing

    private func presentShare(
        artifact: ExportArtifact,
        from presenter: UIViewController,
        sourceItem: UIBarButtonItem?
    ) {
        guard presenter.view.window != nil else {
            exporter.discard(artifact)
            finishExport()
            return
        }
        let share = UIActivityViewController(activityItems: [artifact.fileURL], applicationActivities: nil)
        share.completionWithItemsHandler = { [weak self] _, _, _, _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.exporter.discard(artifact)
                self.finishExport()
            }
        }
        if let popover = share.popoverPresentationController {
            if let sourceItem = sourceItem {
                popover.barButtonItem = sourceItem
            } else {
                popover.sourceView = presenter.view
                popover.sourceRect = CGRect(
                    x: presenter.view.bounds.midX,
                    y: presenter.view.bounds.midY,
                    width: 0,
                    height: 0
                )
                popover.permittedArrowDirections = []
            }
        }
        presenter.present(share, animated: true)
    }

    private func presentFailure(_ error: Error, from presenter: UIViewController) {
        finishExport()
        let message: String
        switch error as? ExportError {
        case .walletUnavailable:
            message = "This wallet is no longer available."
        case .invalidStoredRate:
            message = "Stored exchange-rate data for this wallet needs attention. Nothing was exported."
        case .conversionOverflow:
            message = "An amount is too large to convert safely. Nothing was exported."
        case .repositoryFailure:
            message = "The wallet couldn't be read. Nothing was changed. Please try again."
        case .alreadyInProgress:
            message = "An export is already in progress."
        case .fileCreationFailed:
            message = "A temporary export file couldn't be created. Nothing was changed. Please try again."
        case .encodingFailed, .none:
            message = "The CSV couldn't be created. Your transactions are unchanged. Please try again."
        }
        let alert = UIAlertController(
            title: "Couldn't export wallet",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        alert.view.accessibilityIdentifier = "ExportFailureAlert"
        presenter.present(alert, animated: true)
    }

    private func finishExport() {
        isExporting = false
        onExportStateChanged?()
    }
}
