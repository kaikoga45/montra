import Combine
import Foundation

/// Lightweight navigation state shared by the app root and feature views.
@MainActor
public final class AppRouter: ObservableObject {
    @Published public var selectedTab: AppTab = .overview

    public init() {}

    /// Switches the root `TabView` to the Profiles tab.
    public func showProfilesTab() {
        selectedTab = .profiles
    }
}
