import Foundation

/// Transient bottom toast, e.g. `Transaction deleted` with an `Undo` action.
public struct ToastMessage: Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var text: String
    public var actionTitle: String?

    public init(id: UUID = UUID(), text: String, actionTitle: String? = nil) {
        self.id = id
        self.text = text
        self.actionTitle = actionTitle
    }
}
