import SwiftUI

struct RootView: View {
    @EnvironmentObject private var authService: AuthService

    var body: some View {
        Group {
            if authService.isLoading {
                ProgressView("Loading Lauren…")
                    .font(LauranTheme.bodyFont)
                    .lauranScreenBackground()
                    .accessibilityLabel("Loading Lauren")
            } else if authService.isSignedIn {
                MainTabView()
            } else {
                LoginView()
            }
        }
    }
}

#Preview {
    let dependencies = AppDependencies()
    RootView()
        .environmentObject(dependencies)
        .environmentObject(dependencies.authService)
}
