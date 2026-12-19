import SwiftUI
import UIKit

// MARK: - OverviewSheetDetentController

/// Bridges the Overview profile sheet's content-hugging height to the enclosing
/// `UISheetPresentationController` as a single custom detent.
///
/// The sheet also passes the same height to SwiftUI's `.presentationDetents([.height(...)])`,
/// which configures the initial detent synchronously at presentation. This controller then
/// applies later content/state changes (search results, no-results card, Dynamic Type) reliably
/// to the live presentation controller without a full-height flash or double bottom inset.
struct OverviewSheetDetentController: UIViewControllerRepresentable {
    let height: CGFloat

    func makeUIViewController(context: Context) -> OverviewSheetDetentHostController {
        let controller = OverviewSheetDetentHostController()
        controller.requestedHeight = height
        return controller
    }

    func updateUIViewController(_ uiViewController: OverviewSheetDetentHostController, context: Context) {
        uiViewController.updateHeight(height)
    }
}

// MARK: - OverviewSheetDetentHostController

/// Invisible host controller that finds the sheet presentation controller above it and applies
/// the requested custom detent height. Height changes arriving after the sheet is on screen
/// (search results switching to the compact empty card, or accessibility text-size changes)
/// re-resolve with `animateChanges`; changes during initial presentation are applied directly.
final class OverviewSheetDetentHostController: UIViewController {
    var requestedHeight: CGFloat = 320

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
        // the presentation animation becomes visible.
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

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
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

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if sheet == nil {
            attachIfNeeded(animated: false)
        }
    }

    func updateHeight(_ newHeight: CGFloat) {
        requestedHeight = newHeight
        attachIfNeeded(animated: hasAppeared)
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
            apply(to: sheet, animated: animated && lastAppliedHeight != 0 && hasAppeared)
        }
    }

    private func apply(to sheet: UISheetPresentationController, animated: Bool) {
        let resolvedHeight = requestedHeight
        lastAppliedHeight = resolvedHeight

        let detent = UISheetPresentationController.Detent.custom(identifier: .init("montra.overview.content")) { context in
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
