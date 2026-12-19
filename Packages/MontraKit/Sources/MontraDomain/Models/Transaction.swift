import Foundation

/// A single financial record.
/// - Income/expense: `categoryID` describes the category, `profileID` is the owning profile.
/// - Transfer: `profileID` is the source profile and `transferToProfileID` is the destination.
///   Transfers never carry a category. A transfer is stored once and affects both profiles.
public struct Transaction: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var kind: TransactionKind
    /// Always `> 0`. Direction is expressed by `kind`, never by the sign of the amount.
    public var amount: Decimal
    public var date: Date
    public var title: String
    /// Free-form description text, `""` when none.
    public var details: String
    public var categoryID: UUID?
    public var profileID: UUID
    public var transferToProfileID: UUID?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        kind: TransactionKind,
        amount: Decimal,
        date: Date,
        title: String,
        details: String = "",
        categoryID: UUID? = nil,
        profileID: UUID,
        transferToProfileID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.amount = amount
        self.date = date
        self.title = title
        self.details = details
        self.categoryID = categoryID
        self.profileID = profileID
        self.transferToProfileID = transferToProfileID
        self.createdAt = createdAt
    }

    public var isTransfer: Bool { kind == .transfer }
}
