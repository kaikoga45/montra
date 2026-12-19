import Foundation
import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
enum StoreFixture {
    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = 0
        components.second = 0
        return utcCalendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }

    static func emptyData() -> AppData {
        AppData(profiles: [], categories: SeedData.defaultCategories, transactions: [], settings: AppSettings())
    }

    static func makeEmptyStore(
        backups: PreviewBackupService = PreviewBackupService()
    ) -> (store: MontraStore, persistence: InMemoryAppDataStore, backups: PreviewBackupService) {
        let persistence = InMemoryAppDataStore()
        let store = MontraStore(data: emptyData(), persistence: persistence, backups: backups)
        return (store, persistence, backups)
    }

    static func category(named name: String, kind: CategoryKind, in categories: [MontraDomain.Category]) -> MontraDomain.Category? {
        categories.first(where: { $0.name == name && $0.kind == kind })
    }

    static func categoryID(_ name: String, _ kind: CategoryKind, in store: MontraStore) -> UUID {
        category(named: name, kind: kind, in: store.data.categories)?.id ?? UUID()
    }
}
