import Foundation

/// App-level preferences persisted alongside the data.
public struct AppSettings: Codable, Equatable, Hashable, Sendable {
    public var currency: Currency
    public var appearance: AppearancePreference
    public var backupEnabled: Bool
    public var lastBackupAt: Date?

    public init(
        currency: Currency = .idr,
        appearance: AppearancePreference = .system,
        backupEnabled: Bool = true,
        lastBackupAt: Date? = nil
    ) {
        self.currency = currency
        self.appearance = appearance
        self.backupEnabled = backupEnabled
        self.lastBackupAt = lastBackupAt
    }

    /// Contract defaults: IDR, System, backup enabled, no backup yet.
    public static let standard = AppSettings()
}
