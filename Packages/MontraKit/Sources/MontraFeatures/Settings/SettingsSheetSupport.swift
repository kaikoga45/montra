import SwiftUI
import UIKit
import MontraDesignSystem

// MARK: - Sheet height measurement

/// Natural height of a sheet's padded scroll content, measured by an unconstrained hidden mirror so
/// the sheet can hug its content regardless of the current detent or scroll viewport.
struct SettingsSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    /// Measures the natural height of a sheet's content outside the ScrollView constraint.
    /// Apply to the sheet's outer container and pass the same padded content that lives inside the
    /// ScrollView. Height changes (for example populated ↔ no-results) re-report automatically.
    func settingsSheetNaturalHeight<Content: View>(
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        background(
            GeometryReader { proxy in
                content()
                    .frame(width: proxy.size.width, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                    .background(
                        GeometryReader { inner in
                            Color.clear.preference(
                                key: SettingsSheetHeightKey.self,
                                value: inner.size.height
                            )
                        }
                    )
            }
        )
    }
}

// MARK: - Detent bridge

/// Bridges the measured content height to the enclosing sheet's `UISheetPresentationController`
/// as a single custom detent that re-resolves and animates whenever the measured height changes.
/// SwiftUI's `.presentationDetents([.height(...)])` adds the home-indicator safe area on top of the
/// requested height (double bottom inset) and does not reliably shrink after first presentation.
struct SettingsSheetDetentController: UIViewControllerRepresentable {
    let height: CGFloat

    func makeUIViewController(context: Context) -> SettingsSheetDetentHostController {
        let controller = SettingsSheetDetentHostController()
        controller.requestedHeight = height
        return controller
    }

    func updateUIViewController(_ uiViewController: SettingsSheetDetentHostController, context: Context) {
        uiViewController.updateHeight(height)
    }
}

// MARK: - SettingsSheetDetentHostController

/// Invisible host controller that finds the sheet presentation controller above it and applies the
/// measured custom detent height, animating subsequent changes.
final class SettingsSheetDetentHostController: UIViewController {
    var requestedHeight: CGFloat = 300

    private weak var sheet: UISheetPresentationController?
    private var lastAppliedHeight: CGFloat = 0

    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        self.view = view
    }

    override func willMove(toParent parent: UIViewController?) {
        super.willMove(toParent: parent)
        attachIfNeeded(animated: false)
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        attachIfNeeded(animated: false)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Configure the custom detent before the presentation animation becomes visible so
        // iOS 16 does not present at full height and then shrink.
        attachIfNeeded(animated: false)
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        attachIfNeeded(animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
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

    private func attachIfNeeded(animated: Bool) {
        if sheet == nil {
            sheet = findSheetPresentationController()
        }
        guard let sheet else { return }

        if lastAppliedHeight == 0 || abs(lastAppliedHeight - requestedHeight) > 0.01 {
            apply(to: sheet, animated: animated && lastAppliedHeight != 0)
        }
    }

    private func apply(to sheet: UISheetPresentationController, animated: Bool) {
        let resolvedHeight = requestedHeight
        lastAppliedHeight = resolvedHeight

        let detent = UISheetPresentationController.Detent.custom(identifier: .init("montra.settings.content")) { context in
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

// MARK: - Sheet metrics

/// Shared metrics for the Settings sheets.
enum SettingsSheetMetrics {
    /// Gap above the 44pt sheet header: clears the native grabber and centers the header text at
    /// the same y as the 36pt design header while keeping the 44pt wrapper hit area.
    static let headerTopPadding: CGFloat = 25
    /// Custom Export header sits at the design content inset (13pt grabber + 16pt padding).
    static let exportHeaderTopPadding: CGFloat = 29
    static let horizontalPadding: CGFloat = 16
    /// Bottom clearance comes from the native sheet safe area (single source of truth); no
    /// additional large inner bottom padding is added below the final card.
    static let bottomPadding: CGFloat = 0
    /// Measured calibration between the hidden natural-height mirror and the custom sheet detent
    /// on the preferred simulator (matches Transactions): removes the residual floating-sheet band
    /// so final content lands ~34.5pt above the physical screen bottom.
    static let detentAdjustment: CGFloat = -6.5
    static let rowHeight: CGFloat = 49
    static let twoLineRowHeight: CGFloat = 68
    static let rowHorizontalPadding: CGFloat = 14

    // MARK: Initial detent estimates

    /// Content-hugging detent heights used for the synchronous SwiftUI detent before the hidden
    /// mirror reports its first layout pass. Keeps the initial presentation frame at the final
    /// height on iOS 16 instead of flashing full height, then the measured controller refines it.

    /// Export populated state with the profile cards + All Profiles card.
    static func exportPopulatedInitialHeight(profileCount: Int) -> CGFloat {
        let rows = max(profileCount, 1)
        return 271.5 + 69 * CGFloat(rows)
    }

    /// Single-select profile picker with `profileCount` 60pt two-line-height rows (+1pt separators).
    static func profilePickerInitialHeight(profileCount: Int) -> CGFloat {
        let rows = max(profileCount, 1)
        return 125.5 + 61 * CGFloat(rows)
    }

    /// Import loading state (fixed header, file chip, progress, three steps, footnote).
    static let importLoadingInitialHeight: CGFloat = 307.2

    /// Import preview with optional skipped-rows card and duplicate-choice card.
    static func importPreviewInitialHeight(issueCount: Int, hasDuplicates: Bool) -> CGFloat {
        let issuesHeight: CGFloat = issueCount > 0 ? 34 + 18 * CGFloat(issueCount) : 0
        let duplicatesHeight: CGFloat = hasDuplicates ? 96 : 0
        return 421.8 + issuesHeight + duplicatesHeight
    }

    /// Import success with a two-line summary message.
    static let importSuccessInitialHeight: CGFloat = 314.5

    /// Import failure with the expected-columns card and a three-line message.
    static let importErrorInitialHeight: CGFloat = 396.5
}

// MARK: - Row building blocks

/// Full-bleed 1pt separator inside a grouped card.
struct SettingsRowSeparator: View {
    var body: some View {
        Rectangle()
            .fill(MontraColor.separator)
            .frame(height: 1)
    }
}

/// 36pt Fill circle with a single regular-weight glyph, used by picker rows and the All Profiles row.
struct SettingsRowIcon: View {
    let systemName: String
    var tint: Color = MontraColor.label

    var body: some View {
        ZStack {
            Circle()
                .fill(MontraColor.fill)
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .regular))
                .foregroundColor(tint)
                .frame(width: 18, height: 18)
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }
}

/// Trailing blue single-select checkmark (18pt frame).
struct SettingsCheckmark: View {
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 16, weight: .regular))
            .foregroundColor(MontraColor.accent)
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
    }
}
