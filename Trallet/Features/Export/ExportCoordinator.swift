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
        let message = String(format: NSLocalizedString("Creates a CSV file for %@ with every transaction, including opening balance and top-ups: dates, types, categories, payment methods, amounts, notes, and stored exchange-rate details. Receipt images, locations, coordinates, and other wallets are not included.", comment: "CSV export confirmation message"), wallet.name)
        let alert = UIAlertController(
            title: NSLocalizedString("Export CSV?", comment: "CSV export confirmation title"),
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Dismiss action"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Export CSV", comment: "Confirm CSV export action"), style: .default) { [weak self, weak presenter] _ in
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
            message = NSLocalizedString("This wallet is no longer available.", comment: "Export failure: wallet unavailable")
        case .invalidStoredRate:
            message = NSLocalizedString("Stored exchange-rate data for this wallet needs attention. Nothing was exported.", comment: "Export failure: invalid stored rate")
        case .conversionOverflow:
            message = NSLocalizedString("An amount is too large to convert safely. Nothing was exported.", comment: "Export failure: conversion overflow")
        case .repositoryFailure:
            message = NSLocalizedString("The wallet couldn't be read. Nothing was changed. Please try again.", comment: "Export failure: repository")
        case .alreadyInProgress:
            message = NSLocalizedString("An export is already in progress.", comment: "Export failure: already in progress")
        case .fileCreationFailed:
            message = NSLocalizedString("A temporary export file couldn't be created. Nothing was changed. Please try again.", comment: "Export failure: file creation")
        case .encodingFailed, .none:
            message = NSLocalizedString("The CSV couldn't be created. Your transactions are unchanged. Please try again.", comment: "Export failure: encoding")
        }
        let alert = UIAlertController(
            title: NSLocalizedString("Couldn't export wallet", comment: "Export failure alert title"),
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: "Dismiss alert"), style: .default))
        alert.view.accessibilityIdentifier = "ExportFailureAlert"
        presenter.present(alert, animated: true)
    }

    private func finishExport() {
        isExporting = false
        onExportStateChanged?()
    }
}
