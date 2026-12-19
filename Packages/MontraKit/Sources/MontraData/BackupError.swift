import Foundation

/// Typed backup/restore failures suitable for display in the Settings screen.
public enum BackupError: LocalizedError, Equatable, Sendable {
    /// No backup archive exists yet.
    case missingBackup
    /// The backup file could not be decoded as a `BackupArchive`.
    case corruptArchive
    /// The archive payload no longer matches its stored checksum.
    case checksumMismatch

    public var errorDescription: String? {
        switch self {
        case .missingBackup:
            return "No backup was found."
        case .corruptArchive:
            return "The backup is damaged and can't be read."
        case .checksumMismatch:
            return "The backup failed its integrity check."
        }
    }
}
