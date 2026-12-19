import Foundation
import MontraDomain

/// File-backed JSON persistence.
/// Default location: `Application Support/Montra/app-data.json`. Saves create the directory when
/// needed and write atomically so a crash can never leave a half-written file.
public actor FileAppDataStore: AppDataPersisting {
    /// Folder containing `app-data.json`.
    public nonisolated let directoryURL: URL
    /// Full path of the JSON file.
    public nonisolated let fileURL: URL

    public init(directory: URL? = nil) {
        let resolved = directory ?? FileAppDataStore.defaultDirectory()
        self.directoryURL = resolved
        self.fileURL = resolved.appendingPathComponent("app-data.json", isDirectory: false)
    }

    public func load() async throws -> AppData? {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: fileURL.path) else { return nil }
        let encoded = try Data(contentsOf: fileURL)
        return try AppDataCoding.makeDecoder().decode(AppData.self, from: encoded)
    }

    public func save(_ data: AppData) async throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let encoded = try AppDataCoding.makeEncoder().encode(data)
        try encoded.write(to: fileURL, options: [.atomic])
    }

    /// `Application Support/Montra`, falling back to the temporary directory if unavailable.
    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Montra", isDirectory: true)
    }
}
