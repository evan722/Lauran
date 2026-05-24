import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var dependencies: AppDependencies

    private var coordinator: ConversationCoordinator {
        dependencies.conversationCoordinator
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LauranTheme.sectionSpacing) {
                    headerSection
                    voiceSection
                    GlassesPanelView()
                    ChatLogView(messages: coordinator.messages)
                }
                .padding(20)
            }
            .lauranScreenBackground()
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.large)
        }
        .accessibilityElement(children: .contain)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
            Text("Your walking assistant")
                .font(LauranTheme.headingFont)
                .foregroundStyle(LauranTheme.text)
                .accessibilityAddTraits(.isHeader)

            LauranStatusBadge(
                text: phaseLabel,
                style: badgeStyle(for: coordinator.phase)
            )

            Text(coordinator.liveStatusMessage)
                .font(LauranTheme.bodyFont)
                .foregroundStyle(LauranTheme.textSecondary)
                .accessibilityLabel("Status update: \(coordinator.liveStatusMessage)")
                .accessibilityAddTraits(.updatesFrequently)

            if dependencies.safetyMonitor.isActive {
                Text("Safety alerts are on while the camera is active.")
                    .font(LauranTheme.captionFont)
                    .foregroundStyle(LauranTheme.warning)
            }
        }
    }

    private var phaseLabel: String {
        if let topic = dependencies.visionMonitor.activeTopic {
            return "Watching \(topic.displayName)"
        }
        return coordinator.phase.displayName
    }

    private var voiceSection: some View {
        LauranCard {
            VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                LauranSectionHeading(title: "Ask Lauren")

                Text("Hold the button and ask anything. Examples: “What's the weather?”, “What do you see?”, “Warn me if a car gets close.”")
                    .font(LauranTheme.bodyFont)
                    .foregroundStyle(LauranTheme.textSecondary)

                if !AppConfiguration.isOpenAIConfigured {
                    Text("OpenAI API key is missing. Add Secrets.plist to enable voice responses.")
                        .font(LauranTheme.bodyFont)
                        .foregroundStyle(LauranTheme.warning)
                }

                VoiceHoldButton(
                    isListening: dependencies.speechInputService.isListening,
                    isEnabled: canUseVoice,
                    onPress: {
                        Task { await coordinator.beginVoiceQuestion() }
                    },
                    onRelease: {
                        Task { await coordinator.finishVoiceQuestion() }
                    },
                    onCancel: {
                        coordinator.cancelVoiceQuestion()
                    }
                )

                if let error = coordinator.errorMessage {
                    Text(error)
                        .font(LauranTheme.bodyFont)
                        .foregroundStyle(LauranTheme.error)
                }

                if dependencies.visionMonitor.isMonitoring {
                    Text("Watching: \(dependencies.visionMonitor.lastAnalysisDetail)")
                        .font(LauranTheme.captionFont)
                        .foregroundStyle(LauranTheme.textSecondary)
                } else if dependencies.streamService.isStreaming,
                          !dependencies.yoloProcessor.latestSceneContext.summary.isEmpty {
                    Text("Scene: \(dependencies.yoloProcessor.latestSceneContext.summary)")
                        .font(LauranTheme.captionFont)
                        .foregroundStyle(LauranTheme.textSecondary)
                }
            }
        }
    }

    private var canUseVoice: Bool {
        coordinator.phase == .idle || coordinator.phase == .monitoring || coordinator.phase == .listening
    }

    private func badgeStyle(for phase: AssistantPhase) -> LauranStatusBadge.Style {
        switch phase {
        case .idle: .neutral
        case .listening, .processing, .acknowledging: .active
        case .monitoring: .warning
        case .alerting: .success
        }
    }
}

private struct VoiceHoldButton: View {
    let isListening: Bool
    let isEnabled: Bool
    let onPress: () -> Void
    let onRelease: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: LauranTheme.itemSpacing) {
            Text(isListening ? "Listening… release to send" : "Hold to speak")
                .font(LauranTheme.bodyBoldFont)
                .foregroundStyle(LauranTheme.text)
                .accessibilityHidden(true)

            ZStack {
                RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous)
                    .fill(isListening ? LauranTheme.primary.opacity(0.15) : LauranTheme.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous)
                            .stroke(isListening ? LauranTheme.primary : LauranTheme.border, lineWidth: 2)
                    )

                Text(isListening ? "Release to send" : "Hold to speak")
                    .font(LauranTheme.buttonFont)
                    .foregroundStyle(isListening ? LauranTheme.primary : LauranTheme.text)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 72)
            .contentShape(RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard isEnabled, !isListening else { return }
                        onPress()
                    }
                    .onEnded { _ in
                        guard isListening else { return }
                        onRelease()
                    }
            )
            .accessibilityLabel(isListening ? "Listening. Release to send your question." : "Hold to speak your question.")
            .opacity(isEnabled ? 1 : 0.5)
            .allowsHitTesting(isEnabled)

            if isListening {
                LauranSecondaryButton("Cancel", accessibilityHint: "Stops listening without sending.") {
                    onCancel()
                }
            }
        }
    }
}
