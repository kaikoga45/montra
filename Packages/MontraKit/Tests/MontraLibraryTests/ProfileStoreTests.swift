import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class ProfileStoreTests: XCTestCase {

    func testAddProfileTrimsNameAndAssignsNextUnusedTone() async throws {
        let (store, persistence, _) = StoreFixture.makeEmptyStore()

        let personal = try store.addProfile(name: "  Personal  ", openingBalance: 25_000_000)
        XCTAssertEqual(personal.name, "Personal")
        XCTAssertEqual(personal.colorTone, .blue)
        XCTAssertEqual(personal.openingBalance, 25_000_000)

        let family = try store.addProfile(name: "Family", openingBalance: 8_000_000)
        XCTAssertEqual(family.colorTone, .orange)

        let business = try store.addProfile(name: "Business", openingBalance: 5_000_000)
        XCTAssertEqual(business.colorTone, .purple)

        // Duplicate names are allowed and still get the next unused tone.
        let secondPersonal = try store.addProfile(name: "Personal", openingBalance: 0)
        XCTAssertEqual(secondPersonal.colorTone, .green)
        XCTAssertEqual(secondPersonal.openingBalance, 0)
        XCTAssertEqual(store.data.profiles.count, 4)

        // When all tones are used the assignment cycles back to blue.
        _ = try store.addProfile(name: "Five", openingBalance: 1)
        _ = try store.addProfile(name: "Six", openingBalance: 1)
        let seventh = try store.addProfile(name: "Seven", openingBalance: 1)
        XCTAssertEqual(store.data.profiles.map(\.colorTone), [.blue, .orange, .purple, .green, .red, .pink, .blue])
        XCTAssertEqual(seventh.colorTone, .blue)

        await store.flushPendingWrites()
        let persistedProfiles = await persistence.snapshot()
        XCTAssertEqual(persistedProfiles?.profiles, store.data.profiles)
    }

    func testAddProfileRejectsEmptyNameAndNegativeOpeningBalance() throws {
        let (store, _, _) = StoreFixture.makeEmptyStore()

        XCTAssertThrowsError(try store.addProfile(name: "   ", openingBalance: 100)) { error in
            XCTAssertEqual(error as? MontraStoreError, .emptyName)
        }
        XCTAssertThrowsError(try store.addProfile(name: "", openingBalance: 0)) { error in
            XCTAssertEqual(error as? MontraStoreError, .emptyName)
        }
        XCTAssertThrowsError(try store.addProfile(name: "Personal", openingBalance: -1)) { error in
            XCTAssertEqual(error as? MontraStoreError, .invalidAmount)
        }
        XCTAssertTrue(store.data.profiles.isEmpty)
    }

    func testUpdateProfileValidatesAndPersists() async throws {
        let (store, persistence, _) = StoreFixture.makeEmptyStore()
        let personal = try store.addProfile(name: "Personal", openingBalance: 1_000)

        var edited = personal
        edited.name = "  Main Account  "
        edited.openingBalance = 2_500_000
        try store.updateProfile(edited)

        let updated = try XCTUnwrap(store.data.profiles.first(where: { $0.id == personal.id }))
        XCTAssertEqual(updated.name, "Main Account")
        XCTAssertEqual(updated.openingBalance, 2_500_000)
        XCTAssertEqual(updated.colorTone, personal.colorTone)
        XCTAssertEqual(updated.id, personal.id)

        var emptyName = updated
        emptyName.name = "   "
        XCTAssertThrowsError(try store.updateProfile(emptyName)) { error in
            XCTAssertEqual(error as? MontraStoreError, .emptyName)
        }

        var negative = updated
        negative.openingBalance = -5
        XCTAssertThrowsError(try store.updateProfile(negative)) { error in
            XCTAssertEqual(error as? MontraStoreError, .invalidAmount)
        }

        var unknown = updated
        unknown.id = UUID()
        XCTAssertThrowsError(try store.updateProfile(unknown)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }

        // Failed updates leave data untouched.
        XCTAssertEqual(store.data.profiles, [updated])
        await store.flushPendingWrites()
        let persistedProfiles = await persistence.snapshot()
        XCTAssertEqual(persistedProfiles?.profiles, [updated])
    }

    func testValidateProfileNameAndCanDeleteProfile() throws {
        let (store, _, _) = StoreFixture.makeEmptyStore()
        XCTAssertEqual(store.validateProfileName(""), "Name can't be empty.")
        XCTAssertEqual(store.validateProfileName("  \n "), "Name can't be empty.")
        XCTAssertNil(store.validateProfileName("Personal"))

        let first = try store.addProfile(name: "Personal", openingBalance: 100)
        XCTAssertFalse(store.canDeleteProfile(id: first.id))
        XCTAssertFalse(store.canDeleteProfile(id: UUID()))

        let second = try store.addProfile(name: "Family", openingBalance: 100)
        XCTAssertTrue(store.canDeleteProfile(id: first.id))
        XCTAssertTrue(store.canDeleteProfile(id: second.id))

        try store.deleteProfile(id: second.id)
        XCTAssertFalse(store.canDeleteProfile(id: first.id))
        XCTAssertFalse(store.canDeleteProfile(id: second.id))
    }

    func testDeletingLastProfileThrowsAndKeepsData() async throws {
        let (store, persistence, _) = StoreFixture.makeEmptyStore()
        let only = try store.addProfile(name: "Personal", openingBalance: 1_000)

        XCTAssertThrowsError(try store.deleteProfile(id: only.id)) { error in
            XCTAssertEqual(error as? MontraStoreError, .lastProfile)
        }
        XCTAssertEqual(store.data.profiles, [only])
        await store.flushPendingWrites()
        let persistedProfiles = await persistence.snapshot()
        XCTAssertEqual(persistedProfiles?.profiles, [only])

        XCTAssertThrowsError(try store.deleteProfile(id: UUID())) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
    }

    func testDeleteProfileCascadesTransactionsAndBothTransferSides() async throws {
        let (store, persistence, _) = StoreFixture.makeEmptyStore()
        let a = try store.addProfile(name: "A", openingBalance: 1_000)
        let b = try store.addProfile(name: "B", openingBalance: 2_000)
        let c = try store.addProfile(name: "C", openingBalance: 3_000)
        let food = StoreFixture.categoryID("Food", .expense, in: store)
        let salary = StoreFixture.categoryID("Salary", .income, in: store)
        let date = StoreFixture.date(2026, 12, 10)

        let txA = try store.saveTransaction(id: nil, kind: .expense, amount: 100, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "A expense")
        let txB = try store.saveTransaction(id: nil, kind: .income, amount: 50, date: date, categoryID: salary, profileID: b.id, transferToProfileID: nil, details: "B income")
        let transferAB = try store.saveTransaction(id: nil, kind: .transfer, amount: 200, date: date, categoryID: nil, profileID: a.id, transferToProfileID: b.id, details: "A to B")
        let transferBC = try store.saveTransaction(id: nil, kind: .transfer, amount: 300, date: date, categoryID: nil, profileID: b.id, transferToProfileID: c.id, details: "B to C")
        let transferAC = try store.saveTransaction(id: nil, kind: .transfer, amount: 25, date: date, categoryID: nil, profileID: a.id, transferToProfileID: c.id, details: "A to C")

        // Sanity before deletion.
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 675)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 1_950)
        XCTAssertEqual(BalanceCalculator.balance(for: c.id, in: store.data), 3_325)

        try store.deleteProfile(id: b.id)

        XCTAssertEqual(store.data.profiles.map(\.id), [a.id, c.id])
        let remainingIDs = Set(store.data.transactions.map(\.id))
        XCTAssertEqual(remainingIDs, [txA.id, transferAC.id])
        XCTAssertFalse(remainingIDs.contains(txB.id))
        XCTAssertFalse(remainingIDs.contains(transferAB.id))
        XCTAssertFalse(remainingIDs.contains(transferBC.id))

        // Balances only reflect the remaining records and profiles.
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 875)
        XCTAssertEqual(BalanceCalculator.balance(for: c.id, in: store.data), 3_025)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: store.data), 3_900)

        // Deleting C also removes the remaining A -> C transfer as a pair.
        try store.deleteProfile(id: c.id)
        XCTAssertEqual(store.data.profiles.map(\.id), [a.id])
        XCTAssertEqual(store.data.transactions.map(\.id), [txA.id])
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 900)

        // The last profile cannot be deleted.
        XCTAssertThrowsError(try store.deleteProfile(id: a.id)) { error in
            XCTAssertEqual(error as? MontraStoreError, .lastProfile)
        }
        XCTAssertEqual(store.data.profiles.count, 1)

        await store.flushPendingWrites()
        let persistedProfiles = await persistence.snapshot()
        XCTAssertEqual(persistedProfiles?.profiles, store.data.profiles)
        let persistedTransactions = await persistence.snapshot()
        XCTAssertEqual(persistedTransactions?.transactions, store.data.transactions)
    }

    func testDeletingProfileClearsPendingUndoForRemovedTransaction() throws {
        let (store, _, _) = StoreFixture.makeEmptyStore()
        let a = try store.addProfile(name: "A", openingBalance: 1_000)
        let b = try store.addProfile(name: "B", openingBalance: 1_000)
        let food = StoreFixture.categoryID("Food", .expense, in: store)
        let tx = try store.saveTransaction(id: nil, kind: .expense, amount: 100, date: StoreFixture.date(2026, 12, 10), categoryID: food, profileID: b.id, transferToProfileID: nil, details: "")

        store.deleteTransaction(id: tx.id)
        XCTAssertEqual(store.lastDeletedTransaction?.id, tx.id)

        try store.deleteProfile(id: b.id)
        XCTAssertNil(store.lastDeletedTransaction)
        XCTAssertEqual(store.data.profiles.map(\.id), [a.id])
        XCTAssertTrue(store.data.transactions.isEmpty)
    }
}
