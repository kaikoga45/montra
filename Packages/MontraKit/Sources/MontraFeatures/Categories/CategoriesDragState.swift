import Combine
import Foundation
import MontraDomain

/// Shared drag-and-drop state for reordering categories in edit mode.
///
/// The dragged category and its kind drive the source-row dim and the drop highlight; the active
/// drop target drives the row and trailing-zone highlight. Leaving every drop target schedules a
/// short exit cleanup (cancelled as soon as another target highlights), and a watchdog clears the
/// visuals if a drag ends without any drop callback, such as cancelling outside the app window.
final class CategoriesDragState: ObservableObject {
    @Published private(set) var draggingID: UUID?
    @Published private(set) var draggingKind: CategoryKind?
    @Published private(set) var dropTarget: CategoriesDropTarget?

    private var watchdog: Task<Void, Never>?
    private var exitCleanup: Task<Void, Never>?

    func beginDrag(id: UUID, kind: CategoryKind) {
        exitCleanup?.cancel()
        exitCleanup = nil
        draggingID = id
        draggingKind = kind
        dropTarget = nil
        scheduleWatchdog()
    }

    func endDrag() {
        watchdog?.cancel()
        watchdog = nil
        exitCleanup?.cancel()
        exitCleanup = nil
        if draggingID != nil {
            draggingID = nil
        }
        draggingKind = nil
        if dropTarget != nil {
            dropTarget = nil
        }
    }

    func highlight(_ target: CategoriesDropTarget) {
        exitCleanup?.cancel()
        exitCleanup = nil
        if dropTarget != target {
            dropTarget = target
        }
    }

    func clearHighlight(_ target: CategoriesDropTarget) {
        if dropTarget == target {
            dropTarget = nil
        }
    }

    /// Clears drag visuals shortly after the pointer leaves every drop target. A new highlight
    /// cancels the cleanup, so hovering over a target keeps the state alive while a cancelled drag
    /// that no longer touches a target clears itself quickly.
    func scheduleExitCleanup() {
        guard draggingID != nil else { return }
        exitCleanup?.cancel()
        exitCleanup = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled, let self, self.dropTarget == nil else { return }
            self.endDrag()
        }
    }

    private func scheduleWatchdog() {
        watchdog?.cancel()
        watchdog = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !Task.isCancelled else { return }
            self?.endDrag()
        }
    }
}
