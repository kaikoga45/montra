import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class SettingsBackupStoreTests: XCTestCase {

    // MARK: - Settings

    func testSettingsMutationsUpdateDataAndPersist() async throws {
        let (store, persistence, _) = StoreFixture.makeEmptyStore()
        XCTAssertEqual(store.data.settings, AppSettings())

        store.setCurrency(.usd)
        XCTAssertEqual(store.data.settings.currency, .usd)
        await store.flushPendingWrites()
        let afterCurrency = await persistence.snapshot()
        XCTAssertEqual(afterCurrency?.settings.currency, .usd)

        store.setAppearance(.dark)
        XCTAssertEqual(store.data.settings.appearance, .dark)
        await store.flushPendingWrites()
        let afterAppearance = await persistence.snapshot()
        XCTAssertEqual(afterAppearance?.settings.appearance, .dark)

        store.setBackupEnabled(false)
        XCTAssertFalse(store.data.settings.backupEnabled)
        await store.flushPendingWrites()
        let afterBackupToggle = await persistence.snapshot()
        XCTAssertEqual(afterBackupToggle?.settings.backupEnabled, false)

        store.setCurrency(.idr)
        store.setAppearance(.system)
        store.setBackupEnabled(true)
        await store.flushPendingWrites()
        let afterReset = await persistence.snapshot()
        XCTAssertEqual(afterReset?.settings, AppSettings())
    }

    // MARK: - Backup

    func testPerformBackupSuccessUpdatesLastBackupAndClearsMessage() async throws {
        let backups = PreviewBackupService()
        let (store, persistence, _) = StoreFixture.makeEmptyStore(backups: backups)
        _ = try store.addProfile(name: "Personal", openingBalance: 1_000)
        store.backupMessage = "old message"
        await store.flushPendingWrites()

        await store.performBackup()

        XCTAssertFalse(store.isBackingUp)
        XCTAssertNil(store.backupMessage)
        let lastBackup = await backups.lastBackupDate
        let lastBackupAt = try XCTUnwrap(store.data.settings.lastBackupAt)
        XCTAssertEqual(lastBackupAt, lastBackup)

        let archiveDate = try await backups.backup(store.data)
        XCTAssertNotNil(archiveDate)
        let restoredPayload = try await backups.restore()
        XCTAssertEqual(restoredPayload, store.data)

        await store.flushPendingWrites()
        let persistedSettings = await persistence.snapshot()
        XCTAssertEqual(persistedSettings?.settings.lastBackupAt, lastBackupAt)
    }

    func testPerformBackupFailureShowsMessageAndLeavesDataUnchanged() async throws {
        let previousBackup = StoreFixture.date(2026, 12, 14)
        var initial = StoreFixture.emptyData()
        initial.settings.lastBackupAt = previousBackup
        let backups = PreviewBackupService(available: false)
        let store = MontraStore(data: initial, persistence: InMemoryAppDataStore(), backups: backups)
        let profile = try store.addProfile(name: "Personal", openingBalance: 1_000)
        let before = store.data

        await store.performBackup()

        XCTAssertFalse(store.isBackingUp)
        XCTAssertEqual(store.backupMessage, "iCloud Drive is unavailable. Your data is unchanged — the last good backup is intact.")
        XCTAssertEqual(store.backupMessage, MontraStore.backupFailureMessage)
        XCTAssertEqual(store.data.profiles, [profile])
        XCTAssertEqual(store.data.settings.lastBackupAt, previousBackup)
        XCTAssertEqual(store.data, before)
        let archiveDate = await backups.lastBackupDate
        XCTAssertNil(archiveDate)

        // A later successful backup clears the failure message.
        let healthy = PreviewBackupService()
        let (store2, _, _) = StoreFixture.makeEmptyStore(backups: healthy)
        store2.backupMessage = MontraStore.backupFailureMessage
        await store2.performBackup()
        XCTAssertNil(store2.backupMessage)
        XCTAssertNotNil(store2.data.settings.lastBackupAt)
    }

    // MARK: - Restore

    func testRestoreFromBackupReplacesDataAndKeepsBackupToggle() async throws {
        let categories = SeedData.defaultCategories
        let food = try XCTUnwrap(StoreFixture.category(named: "Food", kind: .expense, in: categories))
        let backupProfile = Profile(name: "Backup Personal", colorTone: .green, openingBalance: 7_000)
        let backupTransaction = Transaction(
            kind: .expense,
            amount: 250,
            date: StoreFixture.date(2026, 12, 1),
            title: "Food",
            details: "From backup",
            categoryID: food.id,
            profileID: backupProfile.id
        )
        let backupDate = StoreFixture.date(2026, 12, 14, 9)
        let backupData = AppData(
            profiles: [backupProfile],
            categories: categories,
            transactions: [backupTransaction],
            settings: AppSettings(currency: .usd, appearance: .dark, backupEnabled: true, lastBackupAt: nil)
        )
        let backups = PreviewBackupService(initialBackup: backupData, backupDate: backupDate)
        let (store, persistence, _) = StoreFixture.makeEmptyStore(backups: backups)
        _ = try store.addProfile(name: "Current", openingBalance: 1)
        store.setBackupEnabled(false)
        await store.flushPendingWrites()

        try await store.restoreFromBackup()

        XCTAssertEqual(store.data.profiles, backupData.profiles)
        XCTAssertEqual(store.data.transactions, backupData.transactions)
        XCTAssertEqual(store.data.categories, backupData.categories)
        XCTAssertEqual(store.data.settings.currency, .usd)
        XCTAssertEqual(store.data.settings.appearance, .dark)
        XCTAssertFalse(store.data.settings.backupEnabled, "The current backup toggle is kept")
        XCTAssertEqual(store.data.settings.lastBackupAt, backupDate)
        XCTAssertNil(store.backupMessage)

        await store.flushPendingWrites()
        let persistedData = await persistence.snapshot()
        XCTAssertEqual(persistedData, store.data)
    }

    func testRestoreFailureThrowsTypedErrorAndKeepsData() async throws {
        let backups = PreviewBackupService()
        let (store, _, _) = StoreFixture.makeEmptyStore(backups: backups)
        let profile = try store.addProfile(name: "Personal", openingBalance: 1_000)
        let before = store.data

        do {
            try await store.restoreFromBackup()
            XCTFail("Expected restore to throw")
        } catch {
            XCTAssertEqual(error as? BackupError, .missingBackup)
        }

        XCTAssertEqual(store.data, before)
        XCTAssertEqual(store.data.profiles, [profile])
        XCTAssertEqual(store.backupMessage, BackupError.missingBackup.localizedDescription)
    }

    func testRestoreFailureKeepsBackupDisabledState() async throws {
        let backups = PreviewBackupService()
        let (store, _, _) = StoreFixture.makeEmptyStore(backups: backups)
        store.setBackupEnabled(false)

        do {
            try await store.restoreFromBackup()
            XCTFail("Expected restore to throw")
        } catch {
            XCTAssertEqual(error as? BackupError, .missingBackup)
        }
        XCTAssertFalse(store.data.settings.backupEnabled)
    }

    // MARK: - Loading

    func testLoadReplacesDataAndLeavesDataWhenNothingPersisted() async throws {
        let saved = SeedData.demo(now: StoreFixture.date(2026, 12, 17), calendar: StoreFixture.utcCalendar)
        let persistence = InMemoryAppDataStore(initialData: saved)
        let store = MontraStore(data: StoreFixture.emptyData(), persistence: persistence, backups: PreviewBackupService())

        await store.load()
        XCTAssertFalse(store.isLoading)
        XCTAssertEqual(store.data, saved)

        // Nothing persisted: keep whatever the store already had.
        let emptyPersistence = InMemoryAppDataStore()
        let existing = SeedData.demo(now: StoreFixture.date(2026, 12, 17), calendar: StoreFixture.utcCalendar)
        let storeWithData = MontraStore(data: existing, persistence: emptyPersistence, backups: PreviewBackupService())
        await storeWithData.load()
        XCTAssertFalse(storeWithData.isLoading)
        XCTAssertEqual(storeWithData.data.profiles, existing.profiles)
        XCTAssertEqual(storeWithData.data.transactions, existing.transactions)
    }

    func testLoadRestoresDefaultCategoriesWhenPersistedCategoriesAreEmpty() async throws {
        let profile = Profile(name: "Solo", colorTone: .blue, openingBalance: 10)
        let saved = AppData(profiles: [profile], categories: [], transactions: [], settings: AppSettings(currency: .usd))
        let persistence = InMemoryAppDataStore(initialData: saved)
        let store = MontraStore(data: StoreFixture.emptyData(), persistence: persistence, backups: PreviewBackupService())

        await store.load()
        XCTAssertEqual(store.data.profiles, [profile])
        XCTAssertEqual(store.data.categories.count, 12)
        XCTAssertEqual(store.data.settings.currency, .usd)
    }

    func testInitFillsDefaultCategoriesWhenGivenNone() async {
        let store = MontraStore(
            data: AppData(profiles: [], categories: [], transactions: [], settings: AppSettings()),
            persistence: InMemoryAppDataStore(),
            backups: PreviewBackupService()
        )
        XCTAssertEqual(store.data.categories.count, 12)
        XCTAssertEqual(store.data.categories.filter(\.isSystem).count, 2)
        XCTAssertNotNil(store.uncategorizedID(for: .expense))
        XCTAssertNotNil(store.uncategorizedID(for: .income))
    }

    func testLoadDemoIfNeededLoadsAndPersistsOnlyWhenNoProfilesExist() async throws {
        let (store, persistence, _) = StoreFixture.makeEmptyStore()
        let now = StoreFixture.date(2026, 12, 17, 15)
        let calendar = StoreFixture.utcCalendar

        await store.loadDemoIfNeeded(now: now, calendar: calendar)

        XCTAssertEqual(store.data.profiles.map(\.name), ["Personal", "Family", "Business"])
        XCTAssertEqual(store.data.transactions.count, 19)
        let persistedProfiles = await persistence.snapshot()
        XCTAssertEqual(persistedProfiles?.profiles, store.data.profiles)
        let persistedTransactions = await persistence.snapshot()
        XCTAssertEqual(persistedTransactions?.transactions, store.data.transactions)

        // Calling again does not overwrite existing data.
        let extra = try store.addProfile(name: "Extra", openingBalance: 1)
        let before = store.data
        await store.loadDemoIfNeeded(now: now, calendar: calendar)
        XCTAssertEqual(store.data.profiles.count, 4)
        XCTAssertTrue(store.data.profiles.contains(extra))
        XCTAssertEqual(store.data.transactions, before.transactions)

        // A store that already has profiles is left untouched.
        let (existingStore, existingPersistence, _) = StoreFixture.makeEmptyStore()
        let existing = try existingStore.addProfile(name: "Only", openingBalance: 5)
        await existingStore.flushPendingWrites()
        let savesBefore = await existingPersistence.saveCount
        await existingStore.loadDemoIfNeeded(now: now, calendar: calendar)
        XCTAssertEqual(existingStore.data.profiles, [existing])
        let savesAfter = await existingPersistence.saveCount
        XCTAssertEqual(savesBefore, savesAfter)
    }
}
