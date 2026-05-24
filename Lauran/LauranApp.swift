import FirebaseCore
import MWDATCore
import SwiftUI
import UIKit

@main
struct LauranApp: App {
    @StateObject private var dependencies: AppDependencies

    init() {
        FirebaseApp.configure()

        do {
            try Wearables.configure()
        } catch {
            assertionFailure("Failed to configure Wearables SDK: \(error)")
        }

        _dependencies = StateObject(wrappedValue: AppDependencies())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(dependencies)
                .environmentObject(dependencies.authService)
                .onOpenURL { url in
                    _ = dependencies.authService.handleURL(url)
                    Task {
                        await dependencies.wearablesManager.handleURL(url)
                    }
                }
                .onAppear {
                    dependencies.bootstrap()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    Task {
                        await dependencies.wearablesManager.refreshConnection()
                    }
                }
        }
    }
}
