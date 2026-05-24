import GoogleSignInSwift
import SwiftUI
import UIKit

struct LoginView: View {
    @EnvironmentObject private var authService: AuthService

  var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LauranTheme.sectionSpacing) {
                VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                    Text("Lauren")
                        .font(LauranTheme.headingFont)
                        .foregroundStyle(LauranTheme.text)
                        .accessibilityAddTraits(.isHeader)

                    Text("Voice guidance for crosswalks using Meta glasses.")
                        .font(LauranTheme.bodyFont)
                        .foregroundStyle(LauranTheme.textSecondary)
                }

                LauranCard {
                    VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                        LauranSectionHeading(title: "Sign in")

                        Text("Use your Google account to continue.")
                            .font(LauranTheme.bodyFont)
                            .foregroundStyle(LauranTheme.textSecondary)

                        GoogleSignInButton(action: signIn)
                            .frame(minHeight: LauranTheme.minTouchTarget)
                            .accessibilityLabel("Sign in with Google")
                            .accessibilityHint("Opens Google sign in.")

                        if authService.isSigningIn {
                            ProgressView("Signing in…")
                                .font(LauranTheme.bodyFont)
                                .accessibilityLabel("Signing in")
                        }

                        if let error = authService.errorMessage {
                            Text(error)
                                .font(LauranTheme.bodyFont)
                                .foregroundStyle(LauranTheme.error)
                                .accessibilityLabel("Sign in error: \(error)")
                        }
                    }
                }
            }
            .padding(20)
        }
        .lauranScreenBackground()
        .accessibilityElement(children: .contain)
    }

    private func signIn() {
        guard let controller = UIApplication.shared.topViewController else {
            authService.errorMessage = "Could not open sign in."
            return
        }

        Task {
            await authService.signInWithGoogle(presenting: controller)
        }
    }
}

private extension UIApplication {
    var topViewController: UIViewController? {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .rootViewController?
            .topMostViewController()
    }
}

private extension UIViewController {
    func topMostViewController() -> UIViewController {
        if let presented = presentedViewController {
            return presented.topMostViewController()
        }
        if let navigation = self as? UINavigationController, let visible = navigation.visibleViewController {
            return visible.topMostViewController()
        }
        if let tab = self as? UITabBarController, let selected = tab.selectedViewController {
            return selected.topMostViewController()
        }
        return self
    }
}
