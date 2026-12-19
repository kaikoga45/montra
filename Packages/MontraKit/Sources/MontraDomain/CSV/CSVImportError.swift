import Foundation

/// Errors thrown while reading a CSV file. Row-level problems are reported as `CSVImportIssue`s
/// instead; this error means the file itself cannot be read as a Montra CSV.
public enum CSVImportError: LocalizedError, Equatable, Sendable {
    /// The file is empty or its header is missing one or more expected columns.
    case invalidFormat(expected: [String])

    public var errorDescription: String? {
        switch self {
        case .invalidFormat(let expected):
            let list = expected.joined(separator: ", ")
            return "This file doesn't look like a Montra export, so nothing was imported. Montra CSV files have these columns: \(list)."
        }
    }

    /// User-facing error copy that names the selected file, matching the import error screen.
    public func message(fileName: String) -> String {
        switch self {
        case .invalidFormat(let expected):
            let list = expected.joined(separator: ", ")
            return "\"\(fileName)\" doesn't look like a Montra export, so nothing was imported. Montra CSV files have these columns: \(list)."
        }
    }
}
