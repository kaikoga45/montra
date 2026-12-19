import MontraDesignSystem
import SwiftUI
import UIKit

// MARK: - OnboardingPageControl

/// Thin wrapper around the native `UIPageControl` used as the onboarding carousel page indicator.
struct OnboardingPageControl: UIViewRepresentable {
    let numberOfPages: Int
    @Binding var currentPage: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UIPageControl {
        let control = UIPageControl()
        control.addTarget(context.coordinator, action: #selector(Coordinator.pageChanged(_:)), for: .valueChanged)
        control.setContentHuggingPriority(.required, for: .vertical)
        control.setContentCompressionResistancePriority(.required, for: .vertical)
        return control
    }

    func updateUIView(_ control: UIPageControl, context: Context) {
        context.coordinator.parent = self
        if control.numberOfPages != numberOfPages {
            control.numberOfPages = numberOfPages
        }
        if control.currentPage != currentPage {
            control.currentPage = currentPage
        }
        control.currentPageIndicatorTintColor = UIColor(MontraColor.accent)
        control.pageIndicatorTintColor = UIColor(MontraColor.tertiaryLabel)
        control.accessibilityLabel = "Page \(currentPage + 1) of \(numberOfPages)"
    }

    final class Coordinator: NSObject {
        var parent: OnboardingPageControl

        init(_ parent: OnboardingPageControl) {
            self.parent = parent
        }

        @objc func pageChanged(_ sender: UIPageControl) {
            guard parent.currentPage != sender.currentPage else { return }
            parent.currentPage = sender.currentPage
        }
    }
}
