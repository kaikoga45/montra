import Foundation
import MontraDomain

// MARK: - EditorSnapshot

/// Snapshot of every editable editor field, used to detect unsaved changes.
struct EditorSnapshot: Equatable {
    var kind: TransactionKind
    var amountText: String
    var date: Date
    var categoryID: UUID?
    var profileID: UUID?
    var transferToProfileID: UUID?
    var details: String
}

// MARK: - EditorFocusField

/// Focusable fields in the transaction editor form.
enum EditorFocusField: Hashable {
    case amount
    case details
}

// MARK: - EditorPickerRoute

/// Pickers and date sheet presented from the transaction editor.
enum EditorPickerRoute: String, Identifiable {
    case category
    case profile
    case from
    case to
    case date

    var id: String { rawValue }
}
