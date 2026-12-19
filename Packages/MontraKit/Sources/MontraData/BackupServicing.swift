import Foundation
import MontraDomain

/// Backup seam for `MontraStore`. The local implementation writes a checksummed file archive;
/// an iCloud Drive implementation can replace it without touching the store or features.
public protocol BackupServicing: Sendable {
    /// Whether backup storage is currently reachable.
    func isAvailable() async -> Bool
    /// Writes a checksummed backup of `data` and returns the completion timestamp.
    func backup(_ data: AppData) async throws -> Date
    /// Reads and verifies the latest backup archive, returning its payload.
    func restore() async throws -> AppData
    /// Creation date of the latest backup archive, or `nil` when none exists.
    var lastBackupDate: Date? { get async }
}
