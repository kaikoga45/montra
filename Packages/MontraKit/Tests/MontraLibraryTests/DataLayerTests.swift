import XCTest
import MontraDomain
@testable import MontraData

final class DataLayerTests: XCTestCase {

    private func makeTempDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("montra-tests-\(UUID().uuidString)", isDirectory: true)
        return url
    }

    private func sampleData() -> AppData {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9, minute: 30, second: 0)) ?? Date(timeIntervalSince1970: 0)
        }
        let categories = SeedData.defaultCategories
        let food = categories.first(where: { $0.name == "Food" && $0.kind == .expense }) ?? categories[0]
        let personal = Profile(name: "Personal", colorTone: .blue, openingBalance: 25_000_000, createdAt: date(2026, 1, 1))
        let family = Profile(name: "Family", colorTone: .orange, openingBalance: 8_000_000, createdAt: date(2026, 1, 1))
        let transactions = [
            Transaction(kind: .expense, amount: 420_000, date: date(2026, 12, 16), title: "Food", details: "Groceries", categoryID: food.id, profileID: personal.id, createdAt: date(2026, 12, 16)),
            Transaction(kind: .transfer, amount: 500_000, date: date(2026, 12, 12), title: "Transfer", details: "Support", profileID: personal.id, transferToProfileID: family.id, createdAt: date(2026, 12, 12)),
        ]
        return AppData(
            profiles: [personal, family],
            categories: categories,
            transactions: transactions,
            settings: AppSettings(currency: .usd, appearance: .dark, backupEnabled: true, lastBackupAt: date(2026, 12, 14)),
            schemaVersion: 1
        )
    }

    // MARK: - FileAppDataStore

    func testFileAppDataStoreSavesLoadsAndOverwrites() async throws {
        let directory = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = FileAppDataStore(directory: directory)
        XCTAssertEqual(store.fileURL.lastPathComponent, "app-data.json")

        let initiallyLoaded = try await store.load()
        XCTAssertNil(initiallyLoaded)

        let data = sampleData()
        try await store.save(data)

        let fileURL = directory.appendingPathComponent("app-data.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        let loaded = try await store.load()
        XCTAssertEqual(loaded, data)

        var updated = data
        updated.profiles.append(Profile(name: "Business", colorTone: .purple, openingBalance: 5_000_000, createdAt: data.profiles[0].createdAt))
        updated.settings.currency = .idr
        try await store.save(updated)
        let reloaded = try await store.load()
        XCTAssertEqual(reloaded, updated)

        // A separate store instance pointed at the same directory sees the saved file.
        let secondStore = FileAppDataStore(directory: directory)
        let secondLoad = try await secondStore.load()
        XCTAssertEqual(secondLoad, updated)
    }

    func testFileAppDataStoreDefaultPaths() {
        let fileStore = FileAppDataStore()
        XCTAssertTrue(fileStore.fileURL.path.hasSuffix("Montra/app-data.json"))
        let defaultDirectory = FileAppDataStore.defaultDirectory()
        XCTAssertEqual(fileStore.directoryURL, defaultDirectory)

        let backupService = LocalBackupService()
        XCTAssertTrue(backupService.fileURL.path.hasSuffix("Montra/Backups/backup.json"))
    }

    // MARK: - LocalBackupService

    func testLocalBackupServiceBackupAndRestore() async throws {
        let directory = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let service = LocalBackupService(directory: directory)
        let available = await service.isAvailable()
        XCTAssertTrue(available)
        let initialDate = await service.lastBackupDate
        XCTAssertNil(initialDate)

        do {
            _ = try await service.restore()
            XCTFail("Expected missingBackup")
        } catch {
            XCTAssertEqual(error as? BackupError, .missingBackup)
        }

        let data = sampleData()
        let returnedDate = try await service.backup(data)
        XCTAssertLessThan(abs(returnedDate.timeIntervalSinceNow), 5)

        let archiveURL = directory.appendingPathComponent("backup.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: archiveURL.path))

        // Archive has a SHA-256 hex checksum over the payload.
        let archiveData = try Data(contentsOf: archiveURL)
        let archive = try AppDataCoding.makeDecoder().decode(BackupArchive.self, from: archiveData)
        XCTAssertEqual(archive.formatVersion, 1)
        XCTAssertEqual(archive.payload, data)
        XCTAssertEqual(archive.checksum.count, 64)
        XCTAssertTrue(archive.checksum.allSatisfy { $0.isHexDigit })
        XCTAssertEqual(archive.checksum, archive.checksum.lowercased())

        let lastDate = await service.lastBackupDate
        XCTAssertEqual(lastDate, archive.createdAt)
        XCTAssertEqual(archive.createdAt.timeIntervalSince(returnedDate), 0, accuracy: 0.002)

        let restored = try await service.restore()
        XCTAssertEqual(restored, data)
    }

    func testLocalBackupServiceDetectsTamperedPayload() async throws {
        let directory = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let service = LocalBackupService(directory: directory)
        let data = sampleData()
        _ = try await service.backup(data)

        let archiveURL = directory.appendingPathComponent("backup.json")
        let archiveData = try Data(contentsOf: archiveURL)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: archiveData) as? [String: Any])
        var payload = try XCTUnwrap(json["payload"] as? [String: Any])
        payload["schemaVersion"] = 99
        json["payload"] = payload
        let tampered = try JSONSerialization.data(withJSONObject: json, options: [])
        try tampered.write(to: archiveURL, options: [.atomic])

        do {
            _ = try await service.restore()
            XCTFail("Expected checksumMismatch")
        } catch {
            XCTAssertEqual(error as? BackupError, .checksumMismatch)
        }

        // The archive still decodes, so its createdAt is still readable.
        let lastDate = await service.lastBackupDate
        XCTAssertNotNil(lastDate)
    }

    func testLocalBackupServiceReportsCorruptArchive() async throws {
        let directory = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let archiveURL = directory.appendingPathComponent("backup.json")
        try Data("not json at all".utf8).write(to: archiveURL)

        let service = LocalBackupService(directory: directory)
        do {
            _ = try await service.restore()
            XCTFail("Expected corruptArchive")
        } catch {
            XCTAssertEqual(error as? BackupError, .corruptArchive)
        }

        let lastDate = await service.lastBackupDate
        XCTAssertNil(lastDate)

        // A new backup repairs the archive.
        let data = sampleData()
        _ = try await service.backup(data)
        let restored = try await service.restore()
        XCTAssertEqual(restored, data)
    }

    // MARK: - In-memory services

    func testInMemoryAppDataStoreAndPreviewBackupService() async throws {
        let data = sampleData()
        let store = InMemoryAppDataStore()
        let initial = try await store.load()
        XCTAssertNil(initial)

        try await store.save(data)
        let loaded = try await store.load()
        XCTAssertEqual(loaded, data)
        let snapshot = await store.snapshot()
        XCTAssertEqual(snapshot, data)
        let count = await store.saveCount
        XCTAssertEqual(count, 1)

        let backups = PreviewBackupService()
        do {
            _ = try await backups.restore()
            XCTFail("Expected missingBackup")
        } catch {
            XCTAssertEqual(error as? BackupError, .missingBackup)
        }
        _ = try await backups.backup(data)
        let restored = try await backups.restore()
        XCTAssertEqual(restored, data)

        let unavailable = PreviewBackupService(available: false)
        let available = await unavailable.isAvailable()
        XCTAssertFalse(available)
    }

    func testBackupErrorMessages() {
        XCTAssertNotNil(BackupError.missingBackup.errorDescription)
        XCTAssertNotNil(BackupError.corruptArchive.errorDescription)
        XCTAssertNotNil(BackupError.checksumMismatch.errorDescription)
        XCTAssertNotEqual(BackupError.missingBackup.errorDescription, BackupError.corruptArchive.errorDescription)
    }
}
