import XCTest
@testable import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class ImportExportStoreTests: XCTestCase {
    private var store: MontraStore!
    private var persistence: InMemoryAppDataStore!
    private var personal: Profile!
    private var family: Profile!

    override func setUp() async throws {
        try await super.setUp()
        let fixture = StoreFixture.makeEmptyStore()
        store = fixture.store
        persistence = fixture.persistence
        personal = try store.addProfile(name: "Personal", openingBalance: 25_000_000)
        family = try store.addProfile(name: "Family", openingBalance: 8_000_000)
        let salary = StoreFixture.categoryID("Salary", .income, in: store)
        let food = StoreFixture.categoryID("Food", .expense, in: store)

        _ = try store.saveTransaction(id: nil, kind: .income, amount: 6_800_000, date: StoreFixture.date(2026, 12, 17), categoryID: salary, profileID: personal.id, transferToProfileID: nil, details: "Monthly salary")
        _ = try store.saveTransaction(id: nil, kind: .expense, amount: 420_000, date: StoreFixture.date(2026, 12, 16), categoryID: food, profileID: personal.id, transferToProfileID: nil, details: "Groceries")
        _ = try store.saveTransaction(id: nil, kind: .transfer, amount: 500_000, date: StoreFixture.date(2026, 12, 12), categoryID: nil, profileID: personal.id, transferToProfileID: family.id, details: "Monthly support")
        await store.flushPendingWrites()
    }

    func testExportCSVUsesStoreDataAndProfileFilter() {
        let all = store.exportCSV(profileIDs: nil)
        XCTAssertEqual(all.rowCount, 4) // income + expense + two transfer legs
        XCTAssertEqual(CSVParser.parse(all.csv).count, 5)

        let personalOnly = store.exportCSV(profileIDs: [personal.id])
        XCTAssertEqual(personalOnly.rowCount, 3)
        XCTAssertTrue(personalOnly.fileDisplayName.hasPrefix("montra-personal-"))

        let familyOnly = store.exportCSV(profileIDs: [family.id])
        XCTAssertEqual(familyOnly.rowCount, 1)
    }

    func testPlanImportDetectsDuplicatesAndCommitRespectsSkipFlag() async throws {
        let export = store.exportCSV(profileIDs: nil)

        let skipPlan = try store.planImport(csvText: export.csv, fileName: export.fileDisplayName, targetProfileID: personal.id, skipDuplicates: true)
        XCTAssertEqual(skipPlan.rowsFound, 4)
        XCTAssertEqual(skipPlan.validCount, 4)
        XCTAssertEqual(skipPlan.newTransactions.count, 3)
        XCTAssertEqual(skipPlan.duplicateCount, 3)
        XCTAssertEqual(skipPlan.importCount, 0)
        XCTAssertEqual(skipPlan.targetProfileID, personal.id)
        XCTAssertTrue(skipPlan.issues.isEmpty)

        let skippedCommit = store.commitImport(skipPlan, skipDuplicates: true)
        XCTAssertEqual(skippedCommit, 0)
        XCTAssertEqual(store.data.transactions.count, 3)

        let importAllPlan = try store.planImport(csvText: export.csv, fileName: export.fileDisplayName, targetProfileID: personal.id, skipDuplicates: false)
        XCTAssertEqual(importAllPlan.duplicateCount, 3)
        XCTAssertEqual(importAllPlan.importCount, 3)
        let allCommit = store.commitImport(importAllPlan, skipDuplicates: false)
        XCTAssertEqual(allCommit, 3)
        XCTAssertEqual(store.data.transactions.count, 6)

        await store.flushPendingWrites()
        let persistedTransactionCount = await persistence.snapshot()
        XCTAssertEqual(persistedTransactionCount?.transactions.count, 6)
    }

    func testCommitImportAppendsIntoEmptyStoreAndPersists() async throws {
        // Same profiles and categories, but no transactions yet.
        let emptyTransactionsData = AppData(
            profiles: store.data.profiles,
            categories: store.data.categories,
            transactions: [],
            settings: store.data.settings
        )
        let targetPersistence = InMemoryAppDataStore()
        let target = MontraStore(data: emptyTransactionsData, persistence: targetPersistence, backups: PreviewBackupService())

        let export = store.exportCSV(profileIDs: nil)
        let plan = try target.planImport(csvText: export.csv, fileName: "montra-export.csv", targetProfileID: nil, skipDuplicates: true)
        XCTAssertEqual(plan.issues, [])
        XCTAssertEqual(plan.rowsFound, 4)
        XCTAssertEqual(plan.validCount, 4)
        XCTAssertEqual(plan.duplicateCount, 0)
        XCTAssertEqual(plan.importCount, 3)
        XCTAssertEqual(plan.newTransactions.count, 3)

        let added = target.commitImport(plan, skipDuplicates: true)
        XCTAssertEqual(added, 3)
        XCTAssertEqual(target.data.transactions.count, 3)

        // Round-tripped balances match the source store.
        for profile in store.data.profiles {
            XCTAssertEqual(
                BalanceCalculator.balance(for: profile.id, in: target.data),
                BalanceCalculator.balance(for: profile.id, in: store.data)
            )
        }
        XCTAssertEqual(
            BalanceCalculator.consolidatedBalance(in: target.data),
            BalanceCalculator.consolidatedBalance(in: store.data)
        )

        await target.flushPendingWrites()
        let persistedTransactionCount = await targetPersistence.snapshot()
        XCTAssertEqual(persistedTransactionCount?.transactions.count, 3)
        let persistedTransactions = await targetPersistence.snapshot()
        XCTAssertEqual(persistedTransactions?.transactions, target.data.transactions)
    }

    func testPlanImportThrowsInvalidFormatAndCommitsNothing() {
        let before = store.data

        XCTAssertThrowsError(try store.planImport(csvText: "name,amount\nLunch,100\n", fileName: "statement.csv", targetProfileID: nil, skipDuplicates: true)) { error in
            XCTAssertEqual(error as? CSVImportError, .invalidFormat(expected: CSVCodec.columns))
        }
        XCTAssertEqual(store.data, before)
    }

    func testSingleProfileExportReportsUnpairedTransferLegAsIssue() throws {
        let emptyTransactionsData = AppData(
            profiles: store.data.profiles,
            categories: store.data.categories,
            transactions: [],
            settings: store.data.settings
        )
        let target = MontraStore(data: emptyTransactionsData, persistence: InMemoryAppDataStore(), backups: PreviewBackupService())
        let export = store.exportCSV(profileIDs: [personal.id])
        let plan = try target.planImport(csvText: export.csv, fileName: export.fileDisplayName, targetProfileID: personal.id, skipDuplicates: true)
        XCTAssertEqual(plan.rowsFound, 3)
        XCTAssertEqual(plan.validCount, 2)
        XCTAssertEqual(plan.issues.count, 1)
        XCTAssertEqual(plan.issues.first?.rowNumber, 1)
        XCTAssertEqual(plan.newTransactions.count, 2)
        XCTAssertEqual(plan.importCount, 2)
        XCTAssertEqual(target.commitImport(plan, skipDuplicates: true), 2)
        XCTAssertEqual(target.data.transactions.count, 2)
    }
}
