import XCTest
import MontraDomain
import MontraData
@testable import MontraLibrary

@MainActor
final class RouterTests: XCTestCase {

    func testRouterDefaultsToOverviewAndSwitchesToProfiles() {
        let router = AppRouter()
        XCTAssertEqual(router.selectedTab, .overview)
        router.showProfilesTab()
        XCTAssertEqual(router.selectedTab, .profiles)
        router.selectedTab = .settings
        XCTAssertEqual(router.selectedTab, .settings)
    }

    func testAppTabCasesAreDistinct() {
        let tabs: [AppTab] = [.overview, .transactions, .profiles, .settings]
        XCTAssertEqual(Set(tabs).count, 4)
    }

    func testToastMessageDefaults() {
        let first = ToastMessage(text: "Transaction deleted", actionTitle: "Undo")
        let second = ToastMessage(text: "Transaction deleted", actionTitle: "Undo")
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertEqual(first.text, "Transaction deleted")
        XCTAssertEqual(first.actionTitle, "Undo")

        let plain = ToastMessage(text: "Saved")
        XCTAssertNil(plain.actionTitle)
        XCTAssertEqual(plain.text, "Saved")
    }

    func testStoreErrorMessagesAreUserFacing() {
        XCTAssertEqual(MontraStoreError.emptyName.errorDescription, "Name can't be empty.")
        XCTAssertEqual(MontraStoreError.invalidAmount.errorDescription, "Enter an amount greater than zero.")
        XCTAssertNotNil(MontraStoreError.lastProfile.errorDescription)
        XCTAssertNotNil(MontraStoreError.notFound.errorDescription)
        XCTAssertNotNil(MontraStoreError.duplicateNotAllowed.errorDescription)
        let inUse = MontraStoreError.categoryInUse(transactionCount: 3)
        XCTAssertTrue(inUse.errorDescription?.contains("3") ?? false)
        XCTAssertTrue(inUse.errorDescription?.contains("Uncategorized") ?? false)
        XCTAssertEqual(MontraStoreError.categoryInUse(transactionCount: 1).errorDescription?.contains("1 transaction uses"), true)
    }

    func testPreviewStoreUsesInMemoryServicesAndDemoData() async throws {
        let preview = MontraStore.preview()
        XCTAssertEqual(preview.data.profiles.count, 3)
        XCTAssertEqual(preview.data.categories.count, 12)

        let profile = try preview.addProfile(name: "Extra", openingBalance: 10)
        XCTAssertEqual(preview.data.profiles.count, 4)
        XCTAssertEqual(profile.colorTone, .green)

        // Preview store does not persist to disk: a fresh preview starts from the demo again.
        let fresh = MontraStore.preview()
        XCTAssertEqual(fresh.data.profiles.count, 3)

        let empty = MontraStore.previewEmpty()
        XCTAssertTrue(empty.data.profiles.isEmpty)
        XCTAssertEqual(empty.data.categories.count, 12)
    }
}
