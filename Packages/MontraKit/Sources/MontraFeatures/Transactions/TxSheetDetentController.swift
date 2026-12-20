import SwiftUI
import UIKit

// MARK: - TxSheetDetentController

/// Bridges measured content-height changes to the enclosing sheet's `UISheetPresentationController`
/// as a single custom detent. Sheet views also pass the same state-derived height to SwiftUI's
/// `.presentationDetents([.height(...)])`, which configures the initial detent synchronously at
/// presentation (avoiding an iOS 16 full-height flash); this controller then applies later
/// content/state changes reliably (Date Range Custom range, blocked editor, pickers, AX headers).
struct TxSheetDetentController: UIViewControllerRepresentable {
    let height: CGFloat

    func makeUIViewController(context: Context) -> TxSheetDetentHostController {
        let controller = TxSheetDetentHostController()
        controller.requestedHeight = height
        return controller
    }

    func updateUIViewController(_ uiViewController: TxSheetDetentHostController, context: Context) {
        uiViewController.updateHeight(height)
    }
}

// MARK: - TxSheetDetentHostController

/// Invisible host controller that finds the sheet presentation controller above it and applies
/// the requested custom detent height, animating later changes (for example when the Date Range
/// sheet reveals its Custom range rows).
final class TxSheetDetentHostController: UIViewController {
    var requestedHeight: CGFloat = 400

    private weak var sheet: UISheetPresentationController?
    private var lastAppliedHeight: CGFloat = 0
    private var attachRetries = 0
    private var hasAppeared = false

    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        self.view = view
    }

    override func willMove(toParent parent: UIViewController?) {
        super.willMove(toParent: parent)
        // Attach as early as the UIKit hierarchy allows so the initial detent is set before
        // the presentation animation becomes visible (iOS 16 in particular).
        attachIfNeeded(animated: false)
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        attachIfNeeded(animated: false)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        attachIfNeeded(animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasAppeared = true
        // Re-assert after SwiftUI's own presentation configuration has settled.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.sheet = self.findSheetPresentationController()
            self.lastAppliedHeight = 0
            self.attachIfNeeded(animated: false)
        }
    }

    func updateHeight(_ newHeight: CGFloat) {
        requestedHeight = newHeight
        attachIfNeeded(animated: true)
    }

    /// Walks the controller hierarchy to find the enclosing sheet presentation controller.
    private func findSheetPresentationController() -> UISheetPresentationController? {
        var candidate: UIViewController? = self
        while let current = candidate {
            if let presentation = current.sheetPresentationController {
                return presentation
            }
            candidate = current.parent
        }
        // Fallback: walk the presented-controller chain of the window's root.
        var presented = view.window?.rootViewController?.presentedViewController
        while let current = presented {
            if let presentation = current.sheetPresentationController {
                return presentation
            }
            presented = current.presentedViewController
        }
        return nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if sheet == nil {
            attachIfNeeded(animated: false)
        }
    }

    private func attachIfNeeded(animated: Bool) {
        if sheet == nil {
            sheet = findSheetPresentationController()
        }
        guard let sheet else {
            // The presentation controller can lag behind SwiftUI's view insertion, especially
            // for sheets nested inside another sheet. Retry briefly until it is reachable.
            guard attachRetries < 30 else { return }
            attachRetries += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.attachIfNeeded(animated: false)
            }
            return
        }
        attachRetries = 0

        if lastAppliedHeight == 0 || abs(lastAppliedHeight - requestedHeight) > 0.01 {
            apply(to: sheet, animated: animated && hasAppeared && lastAppliedHeight != 0)
        }
    }

    private func apply(to sheet: UISheetPresentationController, animated: Bool) {
        let resolvedHeight = requestedHeight
        lastAppliedHeight = resolvedHeight

        let detent = UISheetPresentationController.Detent.custom(identifier: .init("montra.tx.content")) { context in
            min(resolvedHeight, context.maximumDetentValue)
        }
        let applyChanges = {
            sheet.detents = [detent]
            sheet.prefersGrabberVisible = true
            sheet.invalidateDetents()
        }
        if animated {
            sheet.animateChanges(applyChanges)
        } else {
            applyChanges()
        }
    }
}
