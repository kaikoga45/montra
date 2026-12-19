import SwiftUI
import MontraFeatures
import MontraLibrary

@main
struct MontraApp: App {
    @StateObject private var store = MontraStore.live()
    @StateObject private var router = AppRouter()

    private let launchesInDemoMode = CommandLine.arguments.contains("-demo")

    var body: some Scene {
        WindowGroup {
            MontraRootView()
                .environmentObject(store)
                .environmentObject(router)
                .task {
                    await store.load()
                    if launchesInDemoMode {
                        await store.loadDemoIfNeeded()
                    }
                }
        }
    }
}
