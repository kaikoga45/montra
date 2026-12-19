import Foundation
import MontraDomain

/// Checksummed backup envelope. `checksum` is the lowercase SHA-256 hex digest of the encoded
/// `payload`, so restore can detect corruption or tampering before replacing app data.
public struct BackupArchive: Codable, Equatable, Sendable {
    public var formatVersion: Int
    public var createdAt: Date
    public var checksum: String
    public var payload: AppData

    public init(formatVersion: Int = 1, createdAt: Date, checksum: String, payload: AppData) {
        self.formatVersion = formatVersion
        self.createdAt = createdAt
        self.checksum = checksum
        self.payload = payload
    }
}
