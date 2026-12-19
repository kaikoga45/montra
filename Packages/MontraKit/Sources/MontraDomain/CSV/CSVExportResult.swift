import Foundation

/// Result of exporting app data in the Montra CSV format.
public struct CSVExportResult: Equatable, Sendable {
    /// Full CSV text including the header row, using RFC 4180 quoting and CRLF line endings.
    public var csv: String
    /// Number of data rows written (a transfer exported as two legs counts as two rows).
    public var rowCount: Int
    /// Suggested file name, e.g. `montra-export-2026-12-17.csv`.
    public var fileDisplayName: String

    public init(csv: String, rowCount: Int, fileDisplayName: String) {
        self.csv = csv
        self.rowCount = rowCount
        self.fileDisplayName = fileDisplayName
    }
}
