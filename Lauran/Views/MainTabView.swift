import SwiftUI

enum LauranTab: String, CaseIterable, Identifiable {
    case home
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "Home"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .settings: "gearshape.fill"
        }
    }
}

struct MainTabView: View {
    @State private var selectedTab: LauranTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label(LauranTab.home.title, systemImage: LauranTab.home.systemImage)
                }
                .tag(LauranTab.home)
                .accessibilityLabel("Home")
                .accessibilityHint("Talk to Lauren and use your glasses.")

            SettingsView()
                .tabItem {
                    Label(LauranTab.settings.title, systemImage: LauranTab.settings.systemImage)
                }
                .tag(LauranTab.settings)
                .accessibilityLabel("Settings")
                .accessibilityHint("Account and sign out.")
        }
        .tint(LauranTheme.primary)
        .onChange(of: selectedTab) { _, tab in
            UIAccessibility.post(notification: .announcement, argument: "\(tab.title) selected.")
        }
    }
}
