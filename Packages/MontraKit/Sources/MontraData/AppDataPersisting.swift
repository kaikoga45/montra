import Foundation
import MontraDomain

/// Persistence seam for `AppData`. Implementations perform disk/network I/O off the main actor.
public protocol AppDataPersisting: Sendable {
    /// Loads persisted data, or `nil` when nothing has been saved yet.
    func load() async throws -> AppData?
    /// Persists a complete snapshot of app data.
    func save(_ data: AppData) async throws
}
