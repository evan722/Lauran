import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var dependencies: AppDependencies
    @State private var proactiveSafetyEnabled = AssistantSettings.proactiveSafetyEnabled

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LauranTheme.sectionSpacing) {
                    LauranCard {
                        VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                            LauranSectionHeading(title: "Account")

                            accountRow(label: "Name", value: dependencies.authService.displayName)
                            accountRow(label: "Email", value: dependencies.authService.email)

                            LauranPrimaryButton(
                                "Sign out",
                                accessibilityHint: "Signs out of your Google account."
                            ) {
                                dependencies.conversationCoordinator.cancelVoiceQuestion()
                                dependencies.conversationCoordinator.onStreamStopped()
                                dependencies.streamService.stopStream()
                                dependencies.visionMonitor.stopMonitoring()
                                dependencies.authService.signOut()
                            }
                        }
                    }

                    LauranCard {
                        VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                            LauranSectionHeading(title: "Assistant")

                            Toggle(isOn: $proactiveSafetyEnabled) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Safety alerts")
                                        .font(LauranTheme.bodyBoldFont)
                                    Text("Lauren warns you about cars and hazards while the camera is on.")
                                        .font(LauranTheme.captionFont)
                                        .foregroundStyle(LauranTheme.textSecondary)
                                }
                            }
                            .onChange(of: proactiveSafetyEnabled) { _, newValue in
                                AssistantSettings.proactiveSafetyEnabled = newValue
                                dependencies.conversationCoordinator.refreshProactiveSafetySetting()
                            }
                        }
                    }
                }
                .padding(20)
            }
            .lauranScreenBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func accountRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(LauranTheme.bodyBoldFont)
                .foregroundStyle(LauranTheme.text)
            Text(value)
                .font(LauranTheme.bodyFont)
                .foregroundStyle(LauranTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}
