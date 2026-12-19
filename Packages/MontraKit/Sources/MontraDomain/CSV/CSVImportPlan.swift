import Foundation

/// Preview of what importing a CSV file would do. Nothing is written until `apply` runs.
public struct CSVImportPlan: Equatable, Sendable {
    /// Original file name shown in the import UI.
    public var fileName: String
    /// Data rows found in the file (header and blank lines excluded; each transfer leg is a row).
    public var rowsFound: Int
    /// Rows that were valid and produced (or completed) a transaction. Together with `issues.count`
    /// this equals `rowsFound`. A transfer reconstructed from two legs counts two valid rows.
    public var validCount: Int
    /// Number of `newTransactions` that already exist in the target data (same calendar day, amount,
    /// description, kind and profile(s)). Always computed, whether or not duplicates are skipped.
    public var duplicateCount: Int
    /// Rows that were skipped during validation, with reasons.
    public var issues: [CSVImportIssue]
    /// Profile rows with a missing/unknown profile fall back to this profile when supplied.
    public var targetProfileID: UUID?
    /// Transactions that would be created, in file order.
    public var newTransactions: [Transaction]
    /// `newTransactions.count - duplicateCount` when `skipDuplicates` is true, otherwise
    /// `newTransactions.count`.
    public var importCount: Int

    /// Number of skipped invalid rows.
    public var skippedCount: Int { issues.count }

    public init(
        fileName: String,
        rowsFound: Int,
        validCount: Int,
        duplicateCount: Int,
        issues: [CSVImportIssue],
        targetProfileID: UUID?,
        newTransactions: [Transaction],
        importCount: Int
    ) {
        self.fileName = fileName
        self.rowsFound = rowsFound
        self.validCount = validCount
        self.duplicateCount = duplicateCount
        self.issues = issues
        self.targetProfileID = targetProfileID
        self.newTransactions = newTransactions
        self.importCount = importCount
    }
}
