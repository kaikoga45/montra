import Foundation

// MARK: - ProfileRoute

/// Navigation values pushed from the Profiles tab.
enum ProfileRoute: Hashable {
    /// Opens the Edit Profile screen for the profile with the given id.
    case edit(UUID)
    /// Opens the Create Profile screen.
    case new
}
