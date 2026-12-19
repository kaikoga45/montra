import Foundation
import MontraDomain
import SwiftUI
import UniformTypeIdentifiers

/// Drop delegate for a reorderable category row or a section's trailing "move to end" zone.
///
/// The payload is the dragged category's UUID string. Drops are accepted here and validated by the
/// section handler, which ignores unknown, system or cross-section identifiers. Highlighting only
/// appears for drags that started on a user category of the same kind in this section.
struct CategoriesDropDelegate: DropDelegate {
    let target: CategoriesDropTarget
    let kind: CategoryKind
    let dragState: CategoriesDragState
    let onPerformDrop: (UUID, CGPoint) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        true
    }

    func dropEntered(info: DropInfo) {
        highlightIfValid()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        highlightIfValid()
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        dragState.clearHighlight(target)
        if dragState.dropTarget == nil {
            dragState.scheduleExitCleanup()
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        dragState.clearHighlight(target)
        guard let provider = info.itemProviders(for: [.plainText]).first else {
            dragState.endDrag()
            return false
        }
        let location = info.location
        _ = provider.loadObject(ofClass: NSString.self) { object, _ in
            guard let nsString = object as? NSString,
                  let draggedID = UUID(uuidString: nsString as String) else {
                DispatchQueue.main.async {
                    dragState.endDrag()
                }
                return
            }
            DispatchQueue.main.async {
                onPerformDrop(draggedID, location)
            }
        }
        return true
    }

    private func highlightIfValid() {
        guard let draggingKind = dragState.draggingKind, draggingKind == kind else { return }
        dragState.highlight(target)
    }
}
