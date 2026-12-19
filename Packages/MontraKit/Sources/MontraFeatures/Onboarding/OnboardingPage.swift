import Foundation

// MARK: - OnboardingPage

/// Copy and mock illustration shown on each page of the onboarding carousel.
enum OnboardingPage: Int, CaseIterable, Identifiable {
    case profiles
    case track
    case charts
    case backup

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .profiles:
            return "Separate Wealth for Every Profile"
        case .track:
            return "Track Money as It Moves"
        case .charts:
            return "See Your Wealth Over Time"
        case .backup:
            return "Your Data, Your iCloud"
        }
    }

    var subtitle: String {
        switch self {
        case .profiles:
            return "Personal, family or business — each profile keeps its own balance and history, or view them combined."
        case .track:
            return "Record income and expenses by day, and transfer between profiles — both sides update instantly."
        case .charts:
            return "Month, Year or All Time charts for all profiles or just one. Press and drag to explore any day."
        case .backup:
            return "Export and import CSV anytime, and back up everything to your personal iCloud Drive."
        }
    }

    var accessibilitySummary: String {
        switch self {
        case .profiles:
            return "Illustration of separate Personal, Family and Business profiles with their own balances."
        case .track:
            return "Illustration of transaction cards for salary, a transfer to family and groceries."
        case .charts:
            return "Illustration of a total wealth card with a rising chart and a day tooltip."
        case .backup:
            return "Illustration of CSV export and import alongside iCloud Drive backup."
        }
    }

    var isLast: Bool {
        self == .backup
    }
}
