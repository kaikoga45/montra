import CryptoKit
import Foundation
import MontraDomain

/// Local file-backed backup service.
/// Writes a checksummed `BackupArchive` to `Application Support/Montra/Backups/backup.json`
/// (atomic write). This is the simulator/demo implementation behind `BackupServicing`; an iCloud
/// Drive service can be swapped in through the protocol.
public actor LocalBackupService: BackupServicing {
    public static let currentFormatVersion = 1

    /// Folder containing `backup.json`.
    public nonisolated let directoryURL: URL
    /// Full path of the archive file.
    public nonisolated let fileURL: URL

    public init(directory: URL? = nil) {
        let resolved = directory ?? LocalBackupService.defaultDirectory()
        self.directoryURL = resolved
        self.fileURL = resolved.appendingPathComponent("backup.json", isDirectory: false)
    }

    public func isAvailable() async -> Bool {
        true
    }

    public var lastBackupDate: Date? {
        get async {
            guard let archive = try? readArchive() else { return nil }
            return archive.createdAt
        }
    }

    public func backup(_ data: AppData) async throws -> Date {
        let createdAt = Date()
        let checksum = try Self.checksum(for: data)
        let archive = BackupArchive(
            formatVersion: LocalBackupService.currentFormatVersion,
            createdAt: createdAt,
            checksum: checksum,
            payload: data
        )
        let encoded = try AppDataCoding.makeEncoder().encode(archive)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try encoded.write(to: fileURL, options: [.atomic])
        return createdAt
    }

    public func restore() async throws -> AppData {
        let archive = try readArchive()
        let verified = try Self.checksum(for: archive.payload)
        guard verified.lowercased() == archive.checksum.lowercased() else {
            throw BackupError.checksumMismatch
        }
        return archive.payload
    }

    // MARK: - Private

    private func readArchive() throws -> BackupArchive {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw BackupError.missingBackup
        }
        let encoded: Data
        do {
            encoded = try Data(contentsOf: fileURL)
        } catch {
            throw BackupError.corruptArchive
        }
        do {
            return try AppDataCoding.makeDecoder().decode(BackupArchive.self, from: encoded)
        } catch {
            throw BackupError.corruptArchive
        }
    }

    /// Lowercase SHA-256 hex digest of the deterministically encoded payload.
    static func checksum(for payload: AppData) throws -> String {
        let encoded = try AppDataCoding.makeEncoder().encode(payload)
        return SHA256.hash(data: encoded).map { String(format: "%02x", $0) }.joined()
    }

    /// `Application Support/Montra/Backups`, falling back to the temporary directory if unavailable.
    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("Montra", isDirectory: true)
            .appendingPathComponent("Backups", isDirectory: true)
    }
}
