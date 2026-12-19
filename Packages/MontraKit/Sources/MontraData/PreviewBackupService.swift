import Foundation
import MontraDomain

/// In-memory backup service for previews and tests. Mirrors the semantics of
/// `LocalBackupService` without touching the disk.
public actor PreviewBackupService: BackupServicing {
    private var savedPayload: AppData?
    private var savedAt: Date?
    private let available: Bool

    public init(available: Bool = true, initialBackup: AppData? = nil, backupDate: Date? = nil) {
        self.available = available
        self.savedPayload = initialBackup
        self.savedAt = backupDate ?? (initialBackup != nil ? Date() : nil)
    }

    public func isAvailable() async -> Bool {
        available
    }

    public var lastBackupDate: Date? {
        get async { savedAt }
    }

    public func backup(_ data: AppData) async throws -> Date {
        let now = Date()
        savedPayload = data
        savedAt = now
        return now
    }

    public func restore() async throws -> AppData {
        guard let savedPayload else { throw BackupError.missingBackup }
        return savedPayload
    }
}
