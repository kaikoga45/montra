import Foundation

/// Root value persisted by `MontraData` and owned by `MontraStore`.
public struct AppData: Codable, Equatable, Sendable {
    public var profiles: [Profile]
    public var categories: [Category]
    public var transactions: [Transaction]
    public var settings: AppSettings
    public var schemaVersion: Int

    public static let currentSchemaVersion = 1

    public init(
        profiles: [Profile] = [],
        categories: [Category] = [],
        transactions: [Transaction] = [],
        settings: AppSettings = AppSettings(),
        schemaVersion: Int = AppData.currentSchemaVersion
    ) {
        self.profiles = profiles
        self.categories = categories
        self.transactions = transactions
        self.settings = settings
        self.schemaVersion = schemaVersion
    }

    /// Empty data set with the default system categories and default settings.
    public static func empty() -> AppData {
        AppData(profiles: [], categories: SeedData.defaultCategories, transactions: [], settings: AppSettings())
    }
}
