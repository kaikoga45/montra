import SwiftUI
import UIKit

// MARK: - SettingsActivityView

/// UIKit bridge that presents the system share sheet (`UIActivityViewController`) for exported files.
struct SettingsActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
