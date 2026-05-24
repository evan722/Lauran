import SwiftUI

struct GlassesPanelView: View {
    @EnvironmentObject private var dependencies: AppDependencies

    var body: some View {
        LauranCard {
            VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                LauranSectionHeading(title: "Your glasses")

                Text(userStatusSummary)
                    .font(LauranTheme.bodyFont)
                    .foregroundStyle(LauranTheme.textSecondary)
                    .accessibilityLabel("Glasses status: \(userStatusSummary)")

                if let preview = dependencies.streamService.previewImage {
                    StreamPreviewView(
                        image: preview,
                        detections: dependencies.yoloProcessor.detections,
                        yoloStatus: dependencies.yoloProcessor.statusMessage,
                        isModelLoaded: dependencies.yoloProcessor.isModelLoaded
                    )
                    .accessibilityHidden(true)
                }

                if !dependencies.wearablesManager.isRegistered {
                    LauranPrimaryButton(
                        "Connect glasses",
                        accessibilityHint: "Opens Meta AI to connect your glasses."
                    ) {
                        Task { await dependencies.wearablesManager.register() }
                    }
                }

                if dependencies.wearablesManager.isRegistered, !dependencies.wearablesManager.hasCameraPermission {
                    LauranPrimaryButton(
                        "Allow camera",
                        accessibilityHint: "Opens Meta AI to allow camera access."
                    ) {
                        Task { await dependencies.wearablesManager.requestCameraPermission() }
                    }
                }

                if dependencies.streamService.isStreaming {
                    LauranPrimaryButton(
                        "Turn off camera",
                        accessibilityHint: "Stops the camera on your glasses."
                    ) {
                        dependencies.conversationCoordinator.onStreamStopped()
                        dependencies.streamService.stopStream()
                    }
                } else if dependencies.wearablesManager.isRegistered,
                          dependencies.wearablesManager.hasCameraPermission {
                    LauranPrimaryButton(
                        "Turn on camera",
                        accessibilityHint: "Starts the camera on your glasses so Lauren can see what's ahead.",
                        isEnabled: dependencies.wearablesManager.canStartStream
                            && dependencies.streamService.canStartStreaming
                    ) {
                        dependencies.yoloProcessor.start()
                        Task {
                            await dependencies.streamService.startStream()
                            if dependencies.streamService.errorMessage == nil {
                                dependencies.conversationCoordinator.onStreamStarted()
                            } else {
                                dependencies.yoloProcessor.stop()
                            }
                        }
                    }
                }

                if dependencies.wearablesManager.isRegistered {
                    LauranSecondaryButton(
                        "Check connection",
                        accessibilityHint: "Checks whether your glasses are connected."
                    ) {
                        Task { await dependencies.wearablesManager.refreshConnection() }
                    }
                }

                if let error = dependencies.wearablesManager.errorMessage ?? dependencies.streamService.errorMessage {
                    Text(error)
                        .font(LauranTheme.bodyFont)
                        .foregroundStyle(LauranTheme.error)
                        .accessibilityLabel("Glasses problem: \(error)")
                }
            }
        }
    }

    private var userStatusSummary: String {
        if !dependencies.yoloProcessor.isModelLoaded {
            return "Scene detection isn't set up on this device."
        }
        if !dependencies.wearablesManager.isRegistered {
            return "Connect your glasses in the Meta AI app first."
        }
        if !dependencies.wearablesManager.hasCameraPermission {
            return "Allow camera access for Lauran in the Meta AI app."
        }
        if dependencies.streamService.isStreaming {
            return "Camera is on. Lauren can see what's in front of you."
        }
        if dependencies.wearablesManager.canStartStream {
            return "Glasses connected. Turn on the camera when you're ready."
        }
        return "Put on your glasses and open the Meta AI app if you haven't connected yet."
    }
}
