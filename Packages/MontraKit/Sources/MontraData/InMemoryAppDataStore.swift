import Foundation
import MontraDomain

/// In-memory persistence for previews and unit tests. Nothing touches the disk.
public actor InMemoryAppDataStore: AppDataPersisting {
    private var stored: AppData?
    /// Number of `save` calls received, useful for tests that assert persistence was scheduled.
    public private(set) var saveCount: Int = 0

    public init(initialData: AppData? = nil) {
        self.stored = initialData
    }

    public func load() async throws -> AppData? {
        stored
    }

    public func save(_ data: AppData) async throws {
        stored = data
        saveCount += 1
    }

    /// Returns the last saved snapshot without loading it.
    public func snapshot() -> AppData? {
        stored
    }
}
