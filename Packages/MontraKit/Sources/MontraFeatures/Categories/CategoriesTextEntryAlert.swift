import SwiftUI
import UIKit

/// Describes a native text-entry alert (New Category and Rename Category).
struct CategoriesTextEntryRequest: Identifiable {
    let id = UUID()
    let title: String
    let message: String?
    let placeholder: String
    let initialText: String
    let onCommit: (String) -> Void
}

/// Hosts a native `UIAlertController` with a text field for New Category and Rename Category.
///
/// SwiftUI's `.alert` action builder does not reliably refresh a TextField-driven `.disabled`
/// condition or submit on Return on iOS 16 (the Save button could be unusable). Presenting the
/// stock UIKit alert directly keeps Save/Cancel visible and tappable on every supported OS:
/// Save is enabled only while the trimmed text is non-empty (`editingChanged`), keyboard Return
/// submits a valid name, and the alert follows system Dynamic Type and appearance.
struct CategoriesTextEntryAlertHost: UIViewControllerRepresentable {
    @Binding var request: CategoriesTextEntryRequest?

    func makeCoordinator() -> Coordinator {
        Coordinator(request: $request)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        context.coordinator.update(request: request, host: uiViewController)
    }

    static func dismantleUIViewController(_ uiViewController: UIViewController, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UITextFieldDelegate {
        private let requestBinding: Binding<CategoriesTextEntryRequest?>
        private weak var host: UIViewController?
        // Strong references are held until the alert completes so action handlers can still
        // read the field and cancel pending presentations.
        private var alert: UIAlertController?
        private var nameField: UITextField?
        private var saveAction: UIAlertAction?
        private var latestRequest: CategoriesTextEntryRequest?
        private var activeRequest: CategoriesTextEntryRequest?
        private var presentedID: UUID?
        private var finishedIDs: Set<UUID> = []
        private var syncScheduled = false
        private var presentRetries = 0

        init(request: Binding<CategoriesTextEntryRequest?>) {
            self.requestBinding = request
        }

        func update(request: CategoriesTextEntryRequest?, host: UIViewController) {
            if latestRequest?.id != request?.id {
                presentRetries = 0
            }
            latestRequest = request
            self.host = host
            scheduleSync()
        }

        func tearDown() {
            if let alert {
                alert.dismiss(animated: false)
            }
            clearPresentation()
            latestRequest = nil
        }

        // MARK: - Presentation

        private func scheduleSync() {
            guard !syncScheduled else { return }
            syncScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.syncScheduled = false
                self.syncPresentation()
            }
        }

        private func syncPresentation() {
            guard let request = latestRequest else {
                if let alert {
                    clearPresentation()
                    alert.dismiss(animated: true)
                }
                return
            }
            if let alert {
                if presentedID == request.id { return }
                clearPresentation()
                alert.dismiss(animated: false) { [weak self] in
                    self?.scheduleSync()
                }
                return
            }
            present(request)
        }

        private func present(_ request: CategoriesTextEntryRequest) {
            guard let host else { return }
            guard host.view.window != nil, let presenter = Self.topPresenter(from: host) else {
                guard presentRetries < 40 else { return }
                presentRetries += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                    guard let self, self.alert == nil, self.latestRequest?.id == request.id else { return }
                    self.present(request)
                }
                return
            }

            let alert = UIAlertController(title: request.title, message: request.message, preferredStyle: .alert)
            let save = UIAlertAction(title: "Save", style: .default) { [weak self] _ in
                let trimmed = Self.trimmed(self?.nameField?.text)
                self?.finish(request, value: trimmed.isEmpty ? nil : trimmed)
            }
            save.isEnabled = !Self.trimmed(request.initialText).isEmpty
            let cancel = UIAlertAction(title: "Cancel", style: .cancel) { [weak self] _ in
                self?.finish(request, value: nil)
            }
            alert.addAction(cancel)
            alert.addAction(save)
            alert.addTextField { [weak self] field in
                guard let self else { return }
                field.placeholder = request.placeholder
                field.text = request.initialText
                field.returnKeyType = .done
                field.delegate = self
                field.addTarget(self, action: #selector(self.nameFieldDidChange(_:)), for: .editingChanged)
                field.accessibilityLabel = request.placeholder
                self.nameField = field
            }

            self.alert = alert
            self.saveAction = save
            self.activeRequest = request
            self.presentedID = request.id
            presenter.present(alert, animated: true)
        }

        private func clearPresentation() {
            alert = nil
            nameField = nil
            saveAction = nil
            activeRequest = nil
            presentedID = nil
        }

        // MARK: - Text field

        @objc private func nameFieldDidChange(_ field: UITextField) {
            saveAction?.isEnabled = !Self.trimmed(field.text).isEmpty
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            let trimmed = Self.trimmed(textField.text)
            guard !trimmed.isEmpty, let alert, let request = activeRequest else { return false }
            textField.resignFirstResponder()
            alert.dismiss(animated: true) { [weak self] in
                self?.finish(request, value: trimmed)
            }
            return false
        }

        // MARK: - Completion

        private func finish(_ request: CategoriesTextEntryRequest, value: String?) {
            guard !finishedIDs.contains(request.id) else { return }
            finishedIDs.insert(request.id)

            if activeRequest?.id == request.id {
                clearPresentation()
            }
            if requestBinding.wrappedValue?.id == request.id {
                requestBinding.wrappedValue = nil
            }
            guard let value else { return }
            let trimmed = Self.trimmed(value)
            guard !trimmed.isEmpty else { return }
            request.onCommit(trimmed)
        }

        private static func trimmed(_ text: String?) -> String {
            (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }

        private static func topPresenter(from host: UIViewController) -> UIViewController? {
            var top: UIViewController? = host.view.window?.rootViewController ?? host
            while let presented = top?.presentedViewController, !(presented is UIAlertController) {
                top = presented
            }
            if top?.presentedViewController is UIAlertController {
                return nil
            }
            return top
        }
    }
}
