import SwiftUI

@main
struct VarmetaColoringApp: App {
    @StateObject private var coordinator = AppCoordinator(dependencies: .live())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(coordinator)
                .environmentObject(coordinator.dependencies.networkMonitor)
                .environment(\.locale, Locale(identifier: coordinator.settings.localeCode))
                .preferredColorScheme(colorScheme)
                .task {
                    await coordinator.bootstrapIfNeeded()
                }
        }
    }

    private var colorScheme: ColorScheme? {
        switch coordinator.settings.appearance {
        case .light:
            .light
        case .dark:
            .dark
        case .system:
            nil
        }
    }
}
