import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class TransactionStoreTests: XCTestCase {
    private var store: MontraStore!
    private var persistence: InMemoryAppDataStore!
    private var a: Profile!
    private var b: Profile!
    private var c: Profile!
    private var food: UUID!
    private var salary: UUID!
    private var date: Date!

    override func setUp() async throws {
        try await super.setUp()
        let fixture = StoreFixture.makeEmptyStore()
        store = fixture.store
        persistence = fixture.persistence
        a = try store.addProfile(name: "Personal", openingBalance: 1_000)
        b = try store.addProfile(name: "Family", openingBalance: 2_000)
        c = try store.addProfile(name: "Business", openingBalance: 500)
        food = StoreFixture.categoryID("Food", .expense, in: store)
        salary = StoreFixture.categoryID("Salary", .income, in: store)
        date = StoreFixture.date(2026, 12, 10)
    }

    // MARK: - Transfers

    func testSaveTransferValidation() {
        let cases: [(Decimal, UUID, UUID?, MontraStoreError?)] = [
            (0, a.id, b.id, .invalidAmount),
            (-50, a.id, b.id, .invalidAmount),
            (100, a.id, a.id, .duplicateNotAllowed),
            (100, a.id, nil, .notFound),
            (100, UUID(), b.id, .notFound),
            (100, a.id, UUID(), .notFound),
        ]
        for (amount, source, destination, expected) in cases {
            XCTAssertThrowsError(
                try store.saveTransaction(id: nil, kind: .transfer, amount: amount, date: date, categoryID: nil, profileID: source, transferToProfileID: destination, details: "Move")
            ) { error in
                if let expected {
                    XCTAssertEqual(error as? MontraStoreError, expected)
                }
            }
        }
        // A category passed for a transfer is ignored, and no invalid attempt was stored.
        XCTAssertTrue(store.data.transactions.isEmpty)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 1_000)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_000)
    }

    func testSaveTransferSubtractsFromSourceAndAddsToDestination() async throws {
        let transfer = try store.saveTransaction(
            id: nil,
            kind: .transfer,
            amount: 500,
            date: date,
            categoryID: food,
            profileID: a.id,
            transferToProfileID: b.id,
            details: "  Monthly support  "
        )
        XCTAssertEqual(transfer.kind, .transfer)
        XCTAssertEqual(transfer.amount, 500)
        XCTAssertEqual(transfer.title, "Transfer")
        XCTAssertEqual(transfer.details, "Monthly support")
        XCTAssertNil(transfer.categoryID)
        XCTAssertEqual(transfer.profileID, a.id)
        XCTAssertEqual(transfer.transferToProfileID, b.id)
        XCTAssertEqual(transfer.date, date)

        XCTAssertEqual(store.data.transactions.count, 1)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 500)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_500)
        XCTAssertEqual(BalanceCalculator.balance(for: c.id, in: store.data), 500)
        // Transfers are internal movements: consolidated wealth is unchanged.
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: store.data), 3_500)

        await store.flushPendingWrites()
        let persistedTransactions = await persistence.snapshot()
        XCTAssertEqual(persistedTransactions?.transactions, [transfer])
    }

    // MARK: - Income & expense

    func testSaveIncomeAndExpenseValidation() {
        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .expense, amount: 0, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .invalidAmount) }

        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .expense, amount: -10, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .invalidAmount) }

        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: nil, profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .notFound) }

        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: UUID(), profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .notFound) }

        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: food, profileID: UUID(), transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .notFound) }

        // MontraDomain.Category kind must match the transaction kind.
        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .income, amount: 10, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .notFound) }

        XCTAssertThrowsError(
            try store.saveTransaction(id: nil, kind: .expense, amount: 10, date: date, categoryID: salary, profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .notFound) }

        // Editing an unknown id fails.
        XCTAssertThrowsError(
            try store.saveTransaction(id: UUID(), kind: .expense, amount: 10, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "")
        ) { XCTAssertEqual($0 as? MontraStoreError, .notFound) }

        XCTAssertTrue(store.data.transactions.isEmpty)
    }

    func testSaveIncomeAndExpenseDerivesTitleAndUpdatesBalances() throws {
        let expense = try store.saveTransaction(
            id: nil,
            kind: .expense,
            amount: 100,
            date: date,
            categoryID: food,
            profileID: a.id,
            transferToProfileID: b.id,
            details: "  Lunch  "
        )
        XCTAssertEqual(expense.title, "Food")
        XCTAssertEqual(expense.details, "Lunch")
        XCTAssertEqual(expense.categoryID, food)
        XCTAssertEqual(expense.profileID, a.id)
        XCTAssertNil(expense.transferToProfileID)
        XCTAssertEqual(expense.amount, 100)
        XCTAssertNotNil(expense.id.description)

        let income = try store.saveTransaction(
            id: nil,
            kind: .income,
            amount: 300,
            date: date,
            categoryID: salary,
            profileID: b.id,
            transferToProfileID: nil,
            details: ""
        )
        XCTAssertEqual(income.title, "Salary")
        XCTAssertEqual(income.details, "")

        XCTAssertEqual(store.data.transactions.count, 2)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 900)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_300)
        XCTAssertEqual(BalanceCalculator.consolidatedBalance(in: store.data), 3_700)
    }

    // MARK: - Editing

    func testEditingTransactionPreservesIdentityAndCreatedAt() throws {
        let original = try store.saveTransaction(id: nil, kind: .expense, amount: 100, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "Lunch")
        let originalCreatedAt = original.createdAt

        let changedDate = StoreFixture.date(2026, 12, 11)
        let edited = try store.saveTransaction(id: original.id, kind: .expense, amount: 250, date: changedDate, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "  Dinner  ")
        XCTAssertEqual(edited.id, original.id)
        XCTAssertEqual(edited.createdAt, originalCreatedAt)
        XCTAssertEqual(edited.amount, 250)
        XCTAssertEqual(edited.date, changedDate)
        XCTAssertEqual(edited.details, "Dinner")
        XCTAssertEqual(edited.title, "Food")
        XCTAssertEqual(store.data.transactions.count, 1)
        XCTAssertEqual(store.data.transactions.first, edited)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 750)

        // Changing category updates the derived title.
        let housing = StoreFixture.categoryID("Housing", .expense, in: store)
        let moved = try store.saveTransaction(id: original.id, kind: .expense, amount: 250, date: changedDate, categoryID: housing, profileID: a.id, transferToProfileID: nil, details: "Rent")
        XCTAssertEqual(moved.title, "Housing")
        XCTAssertEqual(moved.categoryID, housing)
        XCTAssertEqual(moved.createdAt, originalCreatedAt)
        XCTAssertEqual(store.data.transactions.count, 1)
    }

    func testEditingTransferKeepsIdentityAndMovesMoney() throws {
        let transfer = try store.saveTransaction(id: nil, kind: .transfer, amount: 500, date: date, categoryID: nil, profileID: a.id, transferToProfileID: b.id, details: "")
        XCTAssertEqual(transfer.title, "Transfer")

        let edited = try store.saveTransaction(id: transfer.id, kind: .transfer, amount: 200, date: date, categoryID: nil, profileID: a.id, transferToProfileID: c.id, details: "Moved")
        XCTAssertEqual(edited.id, transfer.id)
        XCTAssertEqual(edited.createdAt, transfer.createdAt)
        XCTAssertEqual(edited.amount, 200)
        XCTAssertEqual(edited.transferToProfileID, c.id)
        XCTAssertEqual(edited.details, "Moved")
        XCTAssertEqual(edited.title, "Transfer")
        XCTAssertEqual(store.data.transactions.count, 1)

        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 800)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_000)
        XCTAssertEqual(BalanceCalculator.balance(for: c.id, in: store.data), 700)
    }

    // MARK: - Delete & undo

    func testDeleteAndUndoExpense() throws {
        let expense = try store.saveTransaction(id: nil, kind: .expense, amount: 100, date: date, categoryID: food, profileID: a.id, transferToProfileID: nil, details: "Lunch")
        XCTAssertNil(store.lastDeletedTransaction)

        // Undo with nothing pending is a no-op.
        store.undoDeleteLastTransaction()
        XCTAssertEqual(store.data.transactions.count, 1)

        store.deleteTransaction(id: expense.id)
        XCTAssertTrue(store.data.transactions.isEmpty)
        XCTAssertEqual(store.lastDeletedTransaction, expense)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 1_000)

        // Deleting an unknown id does nothing and keeps the pending undo intact.
        store.deleteTransaction(id: UUID())
        XCTAssertEqual(store.lastDeletedTransaction, expense)

        store.undoDeleteLastTransaction()
        XCTAssertEqual(store.data.transactions, [expense])
        XCTAssertNil(store.lastDeletedTransaction)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 900)

        // Undo again does nothing and leaves a single copy.
        store.undoDeleteLastTransaction()
        XCTAssertEqual(store.data.transactions.count, 1)
    }

    func testDeleteAndUndoTransferAffectsBothSides() async throws {
        let transfer = try store.saveTransaction(id: nil, kind: .transfer, amount: 500, date: date, categoryID: nil, profileID: a.id, transferToProfileID: b.id, details: "")
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 500)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_500)

        store.deleteTransaction(id: transfer.id)
        XCTAssertTrue(store.data.transactions.isEmpty)
        XCTAssertEqual(store.lastDeletedTransaction, transfer)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 1_000)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_000)

        store.undoDeleteLastTransaction()
        XCTAssertEqual(store.data.transactions, [transfer])
        XCTAssertNil(store.lastDeletedTransaction)
        XCTAssertEqual(BalanceCalculator.balance(for: a.id, in: store.data), 500)
        XCTAssertEqual(BalanceCalculator.balance(for: b.id, in: store.data), 2_500)

        await store.flushPendingWrites()
        let persistedTransactions = await persistence.snapshot()
        XCTAssertEqual(persistedTransactions?.transactions, [transfer])
    }
}
