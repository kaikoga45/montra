import Foundation

/// One category row in a breakdown list or stacked bar.
public struct BreakdownRow: Identifiable, Equatable, Hashable, Sendable {
    /// Category id, or `nil` for the aggregated `Other` row (and for an uncategorized bucket when
    /// no system Uncategorized category exists in the data).
    public var id: UUID?
    public var name: String
    /// Positive magnitude.
    public var amount: Decimal
    /// Fraction of the breakdown total, clamped to `0...1`.
    public var share: Double
    public var tone: PaletteTone
    public var transactionCount: Int

    public init(
        id: UUID?,
        name: String,
        amount: Decimal,
        share: Double,
        tone: PaletteTone,
        transactionCount: Int
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.share = share
        self.tone = tone
        self.transactionCount = transactionCount
    }
}
