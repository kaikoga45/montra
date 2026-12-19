import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - MontraRootView

/// App root that switches between loading, first-run onboarding and the main tab interface.
public struct MontraRootView: View {
    @EnvironmentObject private var store: MontraStore
    @EnvironmentObject private var router: AppRouter
    @State private var didApplyStartTabOverride: Bool = false

    public init() {}

    public var body: some View {
        ZStack {
            MontraColor.background.ignoresSafeArea()
            content
        }
        .tint(MontraColor.accent)
        .preferredColorScheme(colorScheme(for: store.data.settings.appearance))
        .background(MontraColor.background.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.25), value: store.isLoading)
        .animation(.easeInOut(duration: 0.3), value: store.data.profiles.isEmpty)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if store.isLoading {
            ProgressView()
                .transition(.opacity)
        } else if store.data.profiles.isEmpty {
            OnboardingView()
                .transition(.opacity)
        } else {
            mainTabs
                .transition(.opacity)
        }
    }

    private var mainTabs: some View {
        TabView(selection: $router.selectedTab) {
            NavigationStack {
                OverviewView()
            }
            .tabItem {
                Label("Overview", systemImage: "chart.bar.xaxis")
            }
            .tag(AppTab.overview)

            NavigationStack {
                TransactionsView()
            }
            .tabItem {
                Label("Transactions", systemImage: "list.bullet")
            }
            .tag(AppTab.transactions)

            NavigationStack {
                ProfilesView()
            }
            .tabItem {
                Label("Profiles", systemImage: "person.2")
            }
            .tag(AppTab.profiles)

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
            .tag(AppTab.settings)
        }
        .onAppear {
            applyStartTabOverrideIfNeeded()
        }
    }

    // MARK: - Launch Overrides

    /// Selects the tab named by an optional `-startTab overview|transactions|profiles|settings` argument.
    private func applyStartTabOverrideIfNeeded() {
        guard !didApplyStartTabOverride else { return }
        didApplyStartTabOverride = true
        guard let tab = startTabOverride() else { return }
        router.selectedTab = tab
    }

    private func startTabOverride() -> AppTab? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flagIndex = arguments.firstIndex(of: "-startTab"),
              arguments.indices.contains(flagIndex + 1) else {
            return nil
        }
        switch arguments[flagIndex + 1].lowercased() {
        case "overview":
            return .overview
        case "transactions":
            return .transactions
        case "profiles":
            return .profiles
        case "settings":
            return .settings
        default:
            return nil
        }
    }

    // MARK: - Appearance

    private func colorScheme(for appearance: AppearancePreference) -> ColorScheme? {
        switch appearance {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

// MARK: - Previews

#Preview("Root — Onboarding") {
    MontraRootView()
        .environmentObject(MontraStore.previewEmpty())
        .environmentObject(AppRouter())
}

#Preview("Root — Populated") {
    MontraRootView()
        .environmentObject(MontraStore.preview())
        .environmentObject(AppRouter())
}
