import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class CategoryStoreTests: XCTestCase {
    private var store: MontraStore!
    private var persistence: InMemoryAppDataStore!
    private var profile: Profile!
    private var food: MontraDomain.Category!
    private var salary: MontraDomain.Category!
    private var date: Date!

    override func setUp() async throws {
        try await super.setUp()
        let fixture = StoreFixture.makeEmptyStore()
        store = fixture.store
        persistence = fixture.persistence
        profile = try store.addProfile(name: "Personal", openingBalance: 1_000)
        food = try XCTUnwrap(StoreFixture.category(named: "Food", kind: .expense, in: store.data.categories))
        salary = try XCTUnwrap(StoreFixture.category(named: "Salary", kind: .income, in: store.data.categories))
        date = StoreFixture.date(2026, 12, 10)
    }

    func testAddCategoryValidatesAndPersists() async throws {
        let pets = try store.addCategory(name: "  Pets  ", kind: .expense)
        XCTAssertEqual(pets.name, "Pets")
        XCTAssertEqual(pets.kind, .expense)
        XCTAssertFalse(pets.isSystem)
        XCTAssertTrue(store.data.categories.contains(pets))

        let bonus = try store.addCategory(name: "Bonus", kind: .income)
        XCTAssertEqual(bonus.kind, .income)

        XCTAssertThrowsError(try store.addCategory(name: "   ", kind: .expense)) { error in
            XCTAssertEqual(error as? MontraStoreError, .emptyName)
        }
        XCTAssertThrowsError(try store.addCategory(name: "", kind: .income)) { error in
            XCTAssertEqual(error as? MontraStoreError, .emptyName)
        }
        XCTAssertEqual(store.data.categories.count, 14)

        await store.flushPendingWrites()
        let persistedCategories = await persistence.snapshot()
        XCTAssertEqual(persistedCategories?.categories, store.data.categories)
    }

    func testRenameCategoryRules() async throws {
        let pets = try store.addCategory(name: "Pets", kind: .expense)

        try store.renameCategory(id: pets.id, name: "  Hobbies  ")
        XCTAssertEqual(store.data.categories.first(where: { $0.id == pets.id })?.name, "Hobbies")

        XCTAssertThrowsError(try store.renameCategory(id: pets.id, name: "   ")) { error in
            XCTAssertEqual(error as? MontraStoreError, .emptyName)
        }
        XCTAssertEqual(store.data.categories.first(where: { $0.id == pets.id })?.name, "Hobbies")

        XCTAssertThrowsError(try store.renameCategory(id: UUID(), name: "Anything")) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }

        // System categories cannot be renamed.
        let uncategorized = try XCTUnwrap(store.uncategorizedID(for: .expense))
        XCTAssertThrowsError(try store.renameCategory(id: uncategorized, name: "Other")) { error in
            XCTAssertEqual(error as? MontraStoreError, .duplicateNotAllowed)
        }
        XCTAssertEqual(store.data.categories.first(where: { $0.id == uncategorized })?.name, "Uncategorized")

        await store.flushPendingWrites()
        let persistedCategories = await persistence.snapshot()
        XCTAssertEqual(persistedCategories?.categories, store.data.categories)
    }

    func testUncategorizedIDsExistPerKindAndTransactionCount() throws {
        let expenseUncategorized = try XCTUnwrap(store.uncategorizedID(for: .expense))
        let incomeUncategorized = try XCTUnwrap(store.uncategorizedID(for: .income))
        XCTAssertNotEqual(expenseUncategorized, incomeUncategorized)

        let expenseCategory = try XCTUnwrap(store.data.categories.first(where: { $0.id == expenseUncategorized }))
        let incomeCategory = try XCTUnwrap(store.data.categories.first(where: { $0.id == incomeUncategorized }))
        XCTAssertTrue(expenseCategory.isSystem)
        XCTAssertTrue(incomeCategory.isSystem)
        XCTAssertEqual(expenseCategory.kind, .expense)
        XCTAssertEqual(incomeCategory.kind, .income)
        XCTAssertEqual(expenseCategory.name, "Uncategorized")
        XCTAssertEqual(incomeCategory.name, "Uncategorized")

        XCTAssertEqual(store.transactionCount(categoryID: food.id), 0)
        _ = try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: food.id, profileID: profile.id, transferToProfileID: nil, details: "")
        _ = try store.saveTransaction(id: nil, kind: .expense, amount: 20, date: date, categoryID: food.id, profileID: profile.id, transferToProfileID: nil, details: "")
        _ = try store.saveTransaction(id: nil, kind: .income, amount: 30, date: date, categoryID: salary.id, profileID: profile.id, transferToProfileID: nil, details: "")
        XCTAssertEqual(store.transactionCount(categoryID: food.id), 2)
        XCTAssertEqual(store.transactionCount(categoryID: salary.id), 1)
        XCTAssertEqual(store.transactionCount(categoryID: UUID()), 0)
    }

    func testDeleteCategoryRules() throws {
        let hobbies = try store.addCategory(name: "Hobbies", kind: .expense)
        try store.deleteCategory(id: hobbies.id)
        XCTAssertFalse(store.data.categories.contains(where: { $0.id == hobbies.id }))

        XCTAssertThrowsError(try store.deleteCategory(id: hobbies.id)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }

        let pets = try store.addCategory(name: "Pets", kind: .expense)
        _ = try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: pets.id, profileID: profile.id, transferToProfileID: nil, details: "")
        _ = try store.saveTransaction(id: nil, kind: .expense, amount: 20, date: date, categoryID: pets.id, profileID: profile.id, transferToProfileID: nil, details: "")

        XCTAssertThrowsError(try store.deleteCategory(id: pets.id)) { error in
            XCTAssertEqual(error as? MontraStoreError, .categoryInUse(transactionCount: 2))
        }
        XCTAssertTrue(store.data.categories.contains(where: { $0.id == pets.id }))

        // System categories are rejected even when unused.
        let incomeUncategorized = try XCTUnwrap(store.uncategorizedID(for: .income))
        XCTAssertThrowsError(try store.deleteCategory(id: incomeUncategorized)) { error in
            XCTAssertEqual(error as? MontraStoreError, .duplicateNotAllowed)
        }
        XCTAssertTrue(store.data.categories.contains(where: { $0.id == incomeUncategorized }))
    }

    func testReassignAndDeleteMovesTransactionsToUncategorizedOfSameKind() async throws {
        let pets = try store.addCategory(name: "Pets", kind: .expense)
        let tx1 = try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: pets.id, profileID: profile.id, transferToProfileID: nil, details: "Cat food")
        let tx2 = try store.saveTransaction(id: nil, kind: .expense, amount: 20, date: date, categoryID: pets.id, profileID: profile.id, transferToProfileID: nil, details: "Vet")
        let salaryTx = try store.saveTransaction(id: nil, kind: .income, amount: 30, date: date, categoryID: salary.id, profileID: profile.id, transferToProfileID: nil, details: "")

        let expenseUncategorized = try XCTUnwrap(store.uncategorizedID(for: .expense))
        store.reassignAndDeleteCategory(id: pets.id)

        XCTAssertFalse(store.data.categories.contains(where: { $0.id == pets.id }))
        XCTAssertEqual(store.data.categories.first(where: { $0.id == expenseUncategorized })?.name, "Uncategorized")
        XCTAssertEqual(store.data.transactions.first(where: { $0.id == tx1.id })?.categoryID, expenseUncategorized)
        XCTAssertEqual(store.data.transactions.first(where: { $0.id == tx2.id })?.categoryID, expenseUncategorized)
        XCTAssertEqual(store.data.transactions.first(where: { $0.id == salaryTx.id })?.categoryID, salary.id)
        XCTAssertEqual(store.transactionCount(categoryID: expenseUncategorized), 2)
        XCTAssertEqual(store.transactionCount(categoryID: pets.id), 0)

        await store.flushPendingWrites()
        let persistedCategories = await persistence.snapshot()
        XCTAssertEqual(persistedCategories?.categories, store.data.categories)
        let persistedTransactions = await persistence.snapshot()
        XCTAssertEqual(persistedTransactions?.transactions, store.data.transactions)
    }

    func testReassignAndDeleteIgnoresSystemAndUnknownCategories() throws {
        let expenseUncategorized = try XCTUnwrap(store.uncategorizedID(for: .expense))
        let tx = try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: expenseUncategorized, profileID: profile.id, transferToProfileID: nil, details: "")

        store.reassignAndDeleteCategory(id: expenseUncategorized)
        XCTAssertTrue(store.data.categories.contains(where: { $0.id == expenseUncategorized }))
        XCTAssertEqual(store.data.transactions.first(where: { $0.id == tx.id })?.categoryID, expenseUncategorized)

        let countBefore = store.data.categories.count
        store.reassignAndDeleteCategory(id: UUID())
        XCTAssertEqual(store.data.categories.count, countBefore)
        XCTAssertEqual(store.data.transactions.count, 1)
    }
}
