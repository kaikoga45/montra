import XCTest
@testable import MontraDomain

final class ProfileRulesTests: XCTestCase {

    // MARK: - ProfileColorAssigner

    func testNextTonePicksFirstUnusedToneInOrder() {
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: []), .blue)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: [.blue]), .orange)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: [.blue, .orange]), .purple)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: [.orange]), .blue)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: [.blue, .orange, .purple]), .green)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: [.orange, .blue, .purple, .green, .red]), .pink)
    }

    func testNextToneCyclesWhenAllTonesAreUsed() {
        let all = PaletteTone.allCases
        XCTAssertEqual(all, [.blue, .orange, .purple, .green, .red, .pink])
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: all), .blue)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: all + [.blue]), .orange)
        XCTAssertEqual(ProfileColorAssigner.nextTone(used: all + [.blue, .orange]), .purple)
    }

    func testNextToneForProfilesMatchesUsedTones() {
        let profiles = [
            Profile(name: "Personal", colorTone: .blue, openingBalance: 0),
            Profile(name: "Family", colorTone: .orange, openingBalance: 0),
        ]
        XCTAssertEqual(ProfileColorAssigner.nextTone(for: profiles), .purple)
        XCTAssertEqual(ProfileColorAssigner.nextTone(for: []), .blue)
    }

    // MARK: - Profile.initial

    func testProfileInitial() {
        XCTAssertEqual(Profile(name: "personal", colorTone: .blue, openingBalance: 0).initial, "P")
        XCTAssertEqual(Profile(name: "  family  ", colorTone: .blue, openingBalance: 0).initial, "F")
        XCTAssertEqual(Profile(name: "   ", colorTone: .blue, openingBalance: 0).initial, "?")
        XCTAssertEqual(Profile(name: "", colorTone: .blue, openingBalance: 0).initial, "?")
        XCTAssertEqual(Profile(name: "élan", colorTone: .blue, openingBalance: 0).initial, "É")
    }

    // MARK: - InputValidation

    func testProfileAndCategoryNameValidation() {
        XCTAssertEqual(InputValidation.validateProfileName("   "), "Name can't be empty.")
        XCTAssertEqual(InputValidation.validateProfileName(""), "Name can't be empty.")
        XCTAssertNil(InputValidation.validateProfileName("Personal"))
        XCTAssertNil(InputValidation.validateCategoryName("Food"))
        XCTAssertEqual(InputValidation.validateCategoryName("\n\t "), "Name can't be empty.")
        XCTAssertEqual(InputValidation.trimmed("  Lunch  "), "Lunch")
    }

    func testAmountAndOpeningBalanceValidation() {
        XCTAssertTrue(InputValidation.isValidAmount(1))
        XCTAssertFalse(InputValidation.isValidAmount(0))
        XCTAssertFalse(InputValidation.isValidAmount(-5))
        XCTAssertEqual(InputValidation.validateAmount(0), "Enter an amount greater than zero.")
        XCTAssertNil(InputValidation.validateAmount(TestSupport.dec("0.01")))

        XCTAssertTrue(InputValidation.isValidOpeningBalance(0))
        XCTAssertTrue(InputValidation.isValidOpeningBalance(1_000))
        XCTAssertFalse(InputValidation.isValidOpeningBalance(-1))
        XCTAssertNotNil(InputValidation.validateOpeningBalance(-1))
        XCTAssertNil(InputValidation.validateOpeningBalance(0))
    }

    // MARK: - CategoryPalette

    func testCategoryPaletteIsDeterministic() {
        let categories = TestSupport.makeCategories()
        let food = TestSupport.category(named: "Food", kind: .expense, in: categories)
        let housing = TestSupport.category(named: "Housing", kind: .expense, in: categories)
        let transport = TestSupport.category(named: "Transport", kind: .expense, in: categories)
        let shopping = TestSupport.category(named: "Shopping", kind: .expense, in: categories)
        let health = TestSupport.category(named: "Health", kind: .expense, in: categories)
        XCTAssertEqual(food.map { CategoryPalette.tone(for: $0, in: categories) }, .orange)
        XCTAssertEqual(housing.map { CategoryPalette.tone(for: $0, in: categories) }, .red)
        XCTAssertEqual(transport.map { CategoryPalette.tone(for: $0, in: categories) }, .blue)
        XCTAssertEqual(shopping.map { CategoryPalette.tone(for: $0, in: categories) }, .pink)
        XCTAssertEqual(health.map { CategoryPalette.tone(for: $0, in: categories) }, .green)

        // Unknown categories use list position, then a stable name hash.
        let custom = MontraDomain.Category(name: "Pets", kind: .expense)
        let list = [custom, MontraDomain.Category(name: "Gifts", kind: .expense)]
        XCTAssertEqual(CategoryPalette.tone(for: custom, in: list), CategoryPalette.tone(for: custom, in: list))
        XCTAssertEqual(CategoryPalette.tone(for: list[0], in: list), .blue)
        XCTAssertEqual(CategoryPalette.tone(for: list[1], in: list), .orange)
        XCTAssertEqual(CategoryPalette.fallbackTone(forName: "Pets"), CategoryPalette.fallbackTone(forName: "pets"))
        XCTAssertNil(CategoryPalette.namedTone(for: "Pets"))
    }
}
