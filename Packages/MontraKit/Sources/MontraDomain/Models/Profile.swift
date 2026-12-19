import Foundation

/// An independent wealth profile (Personal, Family, Business, ...).
public struct Profile: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var colorTone: PaletteTone
    /// Opening balance in the app currency. Always `>= 0`.
    public var openingBalance: Decimal
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        colorTone: PaletteTone,
        openingBalance: Decimal,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.colorTone = colorTone
        self.openingBalance = openingBalance
        self.createdAt = createdAt
    }

    /// Single-letter avatar initial: first letter uppercased, `?` when the trimmed name is empty.
    public var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        return String(first).uppercased()
    }
}
