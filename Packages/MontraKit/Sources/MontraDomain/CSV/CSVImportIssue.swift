import Foundation

/// A skipped CSV row with a user-facing reason.
public struct CSVImportIssue: Identifiable, Equatable, Hashable, Sendable {
    /// Stable identifier, `"row-<rowNumber>"` by default.
    public var id: String
    /// 1-based index of the data row in the file (the header is not counted, blank lines are
    /// ignored, and data rows are numbered in the order they appear).
    public var rowNumber: Int
    /// Plain-English explanation of why the row was skipped.
    public var reason: String

    public init(id: String, rowNumber: Int, reason: String) {
        self.id = id
        self.rowNumber = rowNumber
        self.reason = reason
    }

    public init(rowNumber: Int, reason: String) {
        self.id = "row-\(rowNumber)"
        self.rowNumber = rowNumber
        self.reason = reason
    }
}
