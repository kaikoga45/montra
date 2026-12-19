import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class CategoryReorderTests: XCTestCase {
    private var store: MontraStore!
    private var persistence: InMemoryAppDataStore!

    override func setUp() async throws {
        try await super.setUp()
        let fixture = StoreFixture.makeEmptyStore()
        store = fixture.store
        persistence = fixture.persistence
    }

    // MARK: - Helpers

    private func names(_ kind: CategoryKind) -> [String] {
        store.data.categories.filter { $0.kind == kind }.map(\.name)
    }

    private func id(_ name: String, _ kind: CategoryKind) throws -> UUID {
        try XCTUnwrap(StoreFixture.category(named: name, kind: kind, in: store.data.categories)?.id, "Missing category \(name)")
    }

    // MARK: - Moving before a target within the same kind

    func testMoveCategoryBeforeAnotherWithinSameKind() async throws {
        let transport = try id("Transport", .expense)
        let food = try id("Food", .expense)
        let incomeBefore = names(.income)
        let incomeIDsBefore = store.data.categories.filter { $0.kind == .income }.map(\.id)

        try store.moveCategory(id: transport, before: food)

        XCTAssertEqual(names(.expense), [
            "Transport", "Food", "Housing", "Shopping", "Utilities",
            "Entertainment", "Health", "Education", "Uncategorized",
        ])
        // Other kind and the system category are untouched.
        XCTAssertEqual(names(.income), incomeBefore)
        XCTAssertEqual(store.data.categories.filter { $0.kind == .income }.map(\.id), incomeIDsBefore)
        XCTAssertEqual(store.data.categories.last?.kind, .income)
        XCTAssertEqual(store.data.categories.last?.name, "Uncategorized")

        await store.flushPendingWrites()
        let persisted = await persistence.snapshot()
        XCTAssertEqual(persisted?.categories, store.data.categories)
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 1)
    }

    func testMoveCategorySeveralPositionsEarlierAndLaterWithinSameKind() async throws {
        // Move Education near the front.
        let education = try id("Education", .expense)
        let housing = try id("Housing", .expense)
        try store.moveCategory(id: education, before: housing)
        XCTAssertEqual(names(.expense), [
            "Food", "Education", "Housing", "Transport", "Shopping",
            "Utilities", "Entertainment", "Health", "Uncategorized",
        ])

        // Move Food later: immediately before Health.
        let food = try id("Food", .expense)
        let health = try id("Health", .expense)
        try store.moveCategory(id: food, before: health)
        XCTAssertEqual(names(.expense), [
            "Education", "Housing", "Transport", "Shopping", "Utilities",
            "Entertainment", "Food", "Health", "Uncategorized",
        ])

        // Global slots keep income in place: expense occupies the first 9 slots, income the last 3.
        XCTAssertEqual(store.data.categories.prefix(9).map(\.kind), Array(repeating: .expense, count: 9))
        XCTAssertEqual(store.data.categories.suffix(3).map(\.kind), Array(repeating: .income, count: 3))
        XCTAssertEqual(names(.income), ["Salary", "Freelance", "Uncategorized"])

        await store.flushPendingWrites()
        let persisted = await persistence.snapshot()
        XCTAssertEqual(persisted?.categories, store.data.categories)
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 2)
    }

    func testMoveIncomeCategoryDoesNotDisturbExpenseSection() async throws {
        let expenseIDsBefore = store.data.categories.filter { $0.kind == .expense }.map(\.id)
        let freelance = try id("Freelance", .income)
        let salary = try id("Salary", .income)

        try store.moveCategory(id: freelance, before: salary)

        XCTAssertEqual(names(.income), ["Freelance", "Salary", "Uncategorized"])
        XCTAssertEqual(store.data.categories.filter { $0.kind == .expense }.map(\.id), expenseIDsBefore)
        XCTAssertEqual(Array(store.data.categories.prefix(9).map(\.name)), [
            "Food", "Housing", "Transport", "Shopping", "Utilities",
            "Entertainment", "Health", "Education", "Uncategorized",
        ])

        await store.flushPendingWrites()
        let persisted = await persistence.snapshot()
        XCTAssertEqual(persisted?.categories, store.data.categories)
    }

    // MARK: - Moving to the end (nil)

    func testMoveCategoryToEndPlacesItBeforeSystemCategoryOfSameKind() async throws {
        let food = try id("Food", .expense)
        let incomeIDsBefore = store.data.categories.filter { $0.kind == .income }.map(\.id)

        try store.moveCategory(id: food, before: nil)

        XCTAssertEqual(names(.expense), [
            "Housing", "Transport", "Shopping", "Utilities", "Entertainment",
            "Health", "Education", "Food", "Uncategorized",
        ])
        XCTAssertEqual(names(.income), ["Salary", "Freelance", "Uncategorized"])
        XCTAssertEqual(store.data.categories.filter { $0.kind == .income }.map(\.id), incomeIDsBefore)

        // Food is the last user expense category; Uncategorized stays last.
        let expenseCategories = store.data.categories.filter { $0.kind == .expense }
        XCTAssertEqual(expenseCategories.suffix(2).map(\.name), ["Food", "Uncategorized"])
        XCTAssertEqual(expenseCategories.last?.isSystem, true)
        XCTAssertEqual(expenseCategories.dropLast().allSatisfy { !$0.isSystem }, true)

        await store.flushPendingWrites()
        let persisted = await persistence.snapshot()
        XCTAssertEqual(persisted?.categories, store.data.categories)
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 1)
    }

    func testMoveOutOfOrderIncomeCategoryToEnd() async throws {
        let salary = try id("Salary", .income)
        try store.moveCategory(id: salary, before: nil)
        XCTAssertEqual(names(.income), ["Freelance", "Salary", "Uncategorized"])
        XCTAssertEqual(names(.expense).last, "Uncategorized")
        XCTAssertEqual(store.data.categories.last?.name, "Uncategorized")
        XCTAssertEqual(store.data.categories.last?.kind, .income)
    }

    // MARK: - No-ops

    func testMoveBeforeOwnIDIsNoOpAndDoesNotPersist() async throws {
        let food = try id("Food", .expense)
        let before = store.data.categories

        try store.moveCategory(id: food, before: food)

        XCTAssertEqual(store.data.categories, before)
        await store.flushPendingWrites()
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 0)
        let persisted = await persistence.snapshot()
        XCTAssertNil(persisted)
    }

    func testMovingToCurrentPositionIsNoOpAndDoesNotPersist() async throws {
        // Food is already immediately before Housing.
        let food = try id("Food", .expense)
        let housing = try id("Housing", .expense)
        let before = store.data.categories

        try store.moveCategory(id: food, before: housing)

        XCTAssertEqual(store.data.categories, before)
        await store.flushPendingWrites()
        var saves = await persistence.saveCount
        XCTAssertEqual(saves, 0)

        // Education is already the last user expense category (before Uncategorized).
        let education = try id("Education", .expense)
        try store.moveCategory(id: education, before: nil)
        XCTAssertEqual(store.data.categories, before)
        await store.flushPendingWrites()
        saves = await persistence.saveCount
        XCTAssertEqual(saves, 0)
        let persisted = await persistence.snapshot()
        XCTAssertNil(persisted)
    }

    // MARK: - Rejections

    func testCrossKindMovesAreRejected() async throws {
        let food = try id("Food", .expense)
        let salary = try id("Salary", .income)
        let before = store.data.categories

        // Expense before income target.
        XCTAssertThrowsError(try store.moveCategory(id: food, before: salary)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        // Income before expense target.
        XCTAssertThrowsError(try store.moveCategory(id: salary, before: food)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        // Income before an expense target that is itself first.
        let housing = try id("Housing", .expense)
        XCTAssertThrowsError(try store.moveCategory(id: salary, before: housing)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }

        XCTAssertEqual(store.data.categories, before)
        await store.flushPendingWrites()
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 0)
        let persisted = await persistence.snapshot()
        XCTAssertNil(persisted)
    }

    func testUnknownIDsAreRejected() async throws {
        let food = try id("Food", .expense)
        let before = store.data.categories

        XCTAssertThrowsError(try store.moveCategory(id: UUID(), before: nil)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        XCTAssertThrowsError(try store.moveCategory(id: UUID(), before: food)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        XCTAssertThrowsError(try store.moveCategory(id: food, before: UUID())) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }

        XCTAssertEqual(store.data.categories, before)
        await store.flushPendingWrites()
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 0)
    }

    // MARK: - System categories

    func testSystemCategoriesCannotBeMovedOrTargetedAndStayLast() async throws {
        let uncategorizedExpense = try id("Uncategorized", .expense)
        let uncategorizedIncome = try id("Uncategorized", .income)
        let food = try id("Food", .expense)
        let housing = try id("Housing", .expense)
        let salary = try id("Salary", .income)
        let before = store.data.categories

        // System category as the moving item.
        XCTAssertThrowsError(try store.moveCategory(id: uncategorizedExpense, before: food)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        XCTAssertThrowsError(try store.moveCategory(id: uncategorizedExpense, before: nil)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        XCTAssertThrowsError(try store.moveCategory(id: uncategorizedIncome, before: nil)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        // Equal id for a system category is still rejected (it is not movable).
        XCTAssertThrowsError(try store.moveCategory(id: uncategorizedExpense, before: uncategorizedExpense)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        // System category as the target, for both kinds.
        XCTAssertThrowsError(try store.moveCategory(id: food, before: uncategorizedExpense)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }
        XCTAssertThrowsError(try store.moveCategory(id: salary, before: uncategorizedIncome)) { error in
            XCTAssertEqual(error as? MontraStoreError, .notFound)
        }

        XCTAssertEqual(store.data.categories, before)
        await store.flushPendingWrites()
        let savesAfterRejections = await persistence.saveCount
        XCTAssertEqual(savesAfterRejections, 0)

        // After valid user reorders, both system categories remain last within their kind.
        try store.moveCategory(id: housing, before: food)
        try store.moveCategory(id: food, before: nil)

        let expense = store.data.categories.filter { $0.kind == .expense }
        let income = store.data.categories.filter { $0.kind == .income }
        XCTAssertEqual(expense.last?.id, uncategorizedExpense)
        XCTAssertEqual(income.last?.id, uncategorizedIncome)
        XCTAssertTrue(expense.last?.isSystem ?? false)
        XCTAssertTrue(income.last?.isSystem ?? false)
        XCTAssertEqual(expense.dropLast().allSatisfy { !$0.isSystem }, true)
        XCTAssertEqual(income.dropLast().allSatisfy { !$0.isSystem }, true)
        XCTAssertEqual(expense.map(\.name), [
            "Housing", "Transport", "Shopping", "Utilities", "Entertainment",
            "Health", "Education", "Food", "Uncategorized",
        ])
        XCTAssertEqual(income.map(\.name), ["Salary", "Freelance", "Uncategorized"])
    }

    func testCustomCategoryAddedAfterSystemCategoriesCanBeReorderedAndSystemStaysLast() async throws {
        let pets = try store.addCategory(name: "Pets", kind: .expense)
        let food = try id("Food", .expense)
        let uncategorizedExpense = try id("Uncategorized", .expense)
        let incomeIDsBefore = store.data.categories.filter { $0.kind == .income }.map(\.id)

        // Newly added categories are appended globally; moving one normalizes system categories
        // to the end of their kind while keeping the income section untouched.
        try store.moveCategory(id: pets.id, before: food)

        XCTAssertEqual(names(.expense), [
            "Pets", "Food", "Housing", "Transport", "Shopping",
            "Utilities", "Entertainment", "Health", "Education", "Uncategorized",
        ])
        XCTAssertEqual(names(.income), ["Salary", "Freelance", "Uncategorized"])
        XCTAssertEqual(store.data.categories.filter { $0.kind == .income }.map(\.id), incomeIDsBefore)

        // The system category is the last expense category even though its global slot changed.
        let expense = store.data.categories.filter { $0.kind == .expense }
        XCTAssertEqual(expense.last?.id, uncategorizedExpense)
        XCTAssertEqual(expense.last?.isSystem, true)

        // Pets can be sent to the end of the user categories (before Uncategorized).
        try store.moveCategory(id: pets.id, before: nil)
        XCTAssertEqual(names(.expense), [
            "Food", "Housing", "Transport", "Shopping", "Utilities",
            "Entertainment", "Health", "Education", "Pets", "Uncategorized",
        ])

        await store.flushPendingWrites()
        let persisted = await persistence.snapshot()
        XCTAssertEqual(persisted?.categories, store.data.categories)
        let saves = await persistence.saveCount
        XCTAssertEqual(saves, 3) // addPets + two moves
    }

    // MARK: - Persistence

    func testMoveCategoryPersistsAsynchronouslyLikeOtherMutations() async throws {
        let transport = try id("Transport", .expense)
        let food = try id("Food", .expense)
        let savesBefore = await persistence.saveCount

        try store.moveCategory(id: transport, before: food)
        // Snapshot is taken asynchronously; after flushing it reflects the reordered categories.
        await store.flushPendingWrites()

        let savesAfter = await persistence.saveCount
        XCTAssertEqual(savesAfter, savesBefore + 1)
        let persisted = await persistence.snapshot()
        XCTAssertEqual(persisted, store.data)
        XCTAssertEqual(persisted?.categories.filter { $0.kind == .expense }.map(\.name), [
            "Transport", "Food", "Housing", "Shopping", "Utilities",
            "Entertainment", "Health", "Education", "Uncategorized",
        ])
    }
}
