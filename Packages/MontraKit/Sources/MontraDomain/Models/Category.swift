import Foundation

/// An income or expense category. System categories (Uncategorized) cannot be renamed or deleted.
public struct Category: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: CategoryKind
    public var isSystem: Bool

    public init(id: UUID = UUID(), name: String, kind: CategoryKind, isSystem: Bool = false) {
        self.id = id
        self.name = name
        self.kind = kind
        self.isSystem = isSystem
    }
}
