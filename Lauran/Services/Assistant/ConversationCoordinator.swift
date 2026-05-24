import Combine
import CoreLocation
import Foundation
import UIKit

@MainActor
final class ConversationCoordinator: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var phase: AssistantPhase = .idle
    @Published private(set) var liveStatusMessage: String = "Ready for your next question."
    @Published var errorMessage: String?

    private let openAI: OpenAIClient
    private let speechInput: SpeechInputService
    private let speechOutput: TextToSpeechService
    private let visionMonitor: VisionMonitor
    private let safetyMonitor: SafetyMonitor
    private let streamService: StreamService
    private let yoloProcessor: YOLOFrameProcessor
    private let intentRouter: IntentRouter
    private let weatherService: WeatherService
    private let locationService: LocationService

    private var monitoringIntent: MonitoringIntent = .none
    private var lastUserRequest: String = ""
    private var chatHistory: [[String: String]] = [
        ["role": "system", "content": SystemPrompt.assistant]
    ]

    init(
        openAI: OpenAIClient,
        speechInput: SpeechInputService,
        speechOutput: TextToSpeechService,
        visionMonitor: VisionMonitor,
        safetyMonitor: SafetyMonitor,
        streamService: StreamService,
        yoloProcessor: YOLOFrameProcessor,
        intentRouter: IntentRouter,
        weatherService: WeatherService,
        locationService: LocationService
    ) {
        self.openAI = openAI
        self.speechInput = speechInput
        self.speechOutput = speechOutput
        self.visionMonitor = visionMonitor
        self.safetyMonitor = safetyMonitor
        self.streamService = streamService
        self.yoloProcessor = yoloProcessor
        self.intentRouter = intentRouter
        self.weatherService = weatherService
        self.locationService = locationService

        wireScenePipeline()
    }

    func beginVoiceQuestion() async {
        guard phase == .idle || phase == .monitoring else { return }
        errorMessage = nil

        let authorized = await speechInput.requestAuthorization()
        guard authorized else {
            errorMessage = SpeechInputError.notAuthorized.localizedDescription
            announce("Microphone permission is required.")
            return
        }

        do {
            setPhase(.listening)
            try speechInput.startListening()
            announce("Listening for your question.")
        } catch {
            errorMessage = error.localizedDescription
            setPhase(monitoringIntent == .none ? .idle : .monitoring)
        }
    }

    func finishVoiceQuestion() async {
        guard speechInput.isListening else { return }

        setPhase(.processing)
        announce("Processing your request.")

        do {
            let transcript = try await speechInput.stopListeningAndTranscribe()
            appendMessage(role: .user, text: transcript)
            lastUserRequest = transcript
            await handleUserTranscript(transcript)
        } catch {
            errorMessage = error.localizedDescription
            setPhase(monitoringIntent == .none ? .idle : .monitoring)
            announce("Could not understand speech. Try again.")
        }
    }

    func cancelVoiceQuestion() {
        speechInput.cancelListening()
        setPhase(monitoringIntent == .none ? .idle : .monitoring)
        announce("Voice input cancelled.")
    }

    func onStreamStarted() {
        yoloProcessor.start()
        startProactiveSafetyIfEnabled()
    }

    func onStreamStopped() {
        safetyMonitor.stop()
        if monitoringIntent != .none {
            stopMonitoring()
        }
        yoloProcessor.stop()
    }

    func refreshProactiveSafetySetting() {
        if streamService.isStreaming, AssistantSettings.proactiveSafetyEnabled {
            startProactiveSafetyIfEnabled()
        } else {
            safetyMonitor.stop()
        }
    }

    private func wireScenePipeline() {
        yoloProcessor.onSceneContext = { [weak self] scene in
            Task { @MainActor [weak self] in
                guard let self else { return }
                await safetyMonitor.ingest(scene: scene)
                await visionMonitor.processScene(scene)
            }
        }
    }

    private func startProactiveSafetyIfEnabled() {
        guard AssistantSettings.proactiveSafetyEnabled, streamService.isStreaming else { return }

        safetyMonitor.start { [weak self] event, scene in
            await self?.handleProactiveSafetyAlert(event: event, scene: scene)
        }
    }

    private func handleUserTranscript(_ transcript: String) async {
        guard AppConfiguration.isOpenAIConfigured else {
            errorMessage = "I can't reach Lauren right now. Try again later."
            setPhase(.idle)
            return
        }

        chatHistory.append(["role": "user", "content": transcript])

        do {
            setPhase(.acknowledging)
            let scene = currentSceneContext()
            let turn = try await intentRouter.route(
                transcript: transcript,
                sceneContext: scene,
                streamActive: streamService.isStreaming,
                chatHistory: chatHistory
            )

            var responseText = turn.spokenResponse

            switch turn.intent {
            case .general:
                if turn.needsWeather {
                    responseText = try await resolveWeatherResponse(transcript: transcript, fallback: turn.spokenResponse)
                } else {
                    responseText = turn.spokenResponse
                }

            case .weather:
                responseText = try await resolveWeatherResponse(transcript: transcript, fallback: turn.spokenResponse)

            case .visionQuestion:
                if streamService.isStreaming, yoloProcessor.isModelLoaded, scene != nil {
                    responseText = try await intentRouter.respondToVisionQuestion(
                        transcript: transcript,
                        sceneContext: scene!,
                        chatHistory: chatHistory
                    )
                } else if !streamService.isStreaming {
                    responseText = "Turn on the camera so I can see what's around you."
                } else {
                    responseText = turn.spokenResponse
                }

            case .startMonitoring:
                if let topic = turn.monitorTopic {
                    startMonitoring(topic: topic, confirmation: turn.spokenResponse)
                    responseText = turn.spokenResponse
                } else {
                    responseText = "What should I watch for — the crosswalk, vehicles, or your surroundings?"
                }

            case .stopMonitoring:
                stopMonitoring()
                responseText = turn.spokenResponse.isEmpty ? "Stopped watching." : turn.spokenResponse
            }

            chatHistory.append(["role": "assistant", "content": responseText])
            appendMessage(role: .assistant, text: responseText, usedVision: turn.intent == .visionQuestion && streamService.isStreaming)

            try await speakResponse(responseText)
            setPhase(monitoringIntent == .none ? .idle : .monitoring)
            announce(monitoringStatusMessage())
        } catch {
            errorMessage = error.localizedDescription
            setPhase(monitoringIntent == .none ? .idle : .monitoring)
            announce("There was a problem reaching Lauren.")
        }
    }

    private func resolveWeatherResponse(transcript: String, fallback: String) async throws -> String {
        guard AppConfiguration.isOpenWeatherConfigured else {
            return "Weather isn't set up yet. Add OPENWEATHER_API_KEY to Secrets.plist and allow location access."
        }

        do {
            let location = try await locationService.currentLocation()
            let weather = try await weatherService.fetchCurrentWeather(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            )
            return try await intentRouter.respondWithWeather(
                transcript: transcript,
                weather: weather,
                chatHistory: chatHistory
            )
        } catch let error as LocationError {
            return error.localizedDescription
        } catch {
            return fallback.isEmpty ? "I couldn't fetch the weather right now." : fallback
        }
    }

    private func startMonitoring(topic: MonitoringTopic, confirmation: String) {
        guard streamService.isStreaming else {
            errorMessage = "Turn on the camera first, then ask me to watch."
            monitoringIntent = .none
            return
        }

        guard yoloProcessor.isModelLoaded else {
            errorMessage = "Scene detection isn't available on this phone."
            monitoringIntent = .none
            return
        }

        yoloProcessor.start()
        monitoringIntent = .topic(topic)
        setPhase(.monitoring)
        announce("Watching \(topic.displayName).")

        visionMonitor.startMonitoring(topic: topic) { [weak self] scene, activeTopic in
            await self?.handleMonitoringUpdate(scene: scene, topic: activeTopic)
        }

        _ = confirmation
    }

    private func stopMonitoring() {
        monitoringIntent = .none
        visionMonitor.stopMonitoring()
        setPhase(.idle)
        announce("Stopped watching.")
    }

    private func handleMonitoringUpdate(scene: SceneContext, topic: MonitoringTopic) async {
        guard monitoringIntent.topic == topic else { return }

        setPhase(.alerting)
        announce("Scene change detected.")

        let context = SystemPrompt.monitoringAlertPrompt(
            topic: topic,
            scene: scene,
            userRequest: lastUserRequest
        )

        do {
            let alertText = try await openAI.chat(messages: chatHistory + [
                ["role": "user", "content": context]
            ])
            chatHistory.append(["role": "assistant", "content": alertText])
            appendMessage(role: .assistant, text: alertText, usedVision: true)
            try await speakResponse(alertText)
        } catch {
            errorMessage = error.localizedDescription
        }

        stopMonitoring()
        lastUserRequest = ""
        setPhase(.idle)
        announce("Ready for your next question.")
    }

    private func handleProactiveSafetyAlert(event: SafetyEvent, scene: SceneContext) async {
        guard phase != .listening && phase != .processing && phase != .acknowledging else { return }

        setPhase(.alerting)
        announce("Safety alert.")

        do {
            let alertText = try await intentRouter.phraseSafetyAlert(
                event: event,
                sceneContext: scene,
                chatHistory: chatHistory
            )
            chatHistory.append(["role": "system", "content": "Proactive safety: \(event.detail)"])
            chatHistory.append(["role": "assistant", "content": alertText])
            appendMessage(role: .assistant, text: alertText, usedVision: true, isSafetyAlert: true)
            try await speakResponse(alertText)
        } catch {
            errorMessage = error.localizedDescription
        }

        setPhase(monitoringIntent == .none ? .idle : .monitoring)
        announce(monitoringStatusMessage())
    }

    private func currentSceneContext() -> SceneContext? {
        guard streamService.isStreaming, yoloProcessor.isModelLoaded else { return nil }
        let scene = yoloProcessor.latestSceneContext
        return scene == .empty ? nil : scene
    }

    private func monitoringStatusMessage() -> String {
        if let topic = monitoringIntent.topic {
            return "Watching \(topic.displayName)."
        }
        if safetyMonitor.isActive {
            return "Watching for hazards."
        }
        return "Ready for your next question."
    }

    private func speakResponse(_ text: String) async throws {
        if AppConfiguration.isOpenAIConfigured {
            try await speechOutput.speak(text: text, using: openAI)
        } else {
            try await speechOutput.speakLocally(text: text)
        }
    }

    private func appendMessage(role: ChatRole, text: String, usedVision: Bool = false, isSafetyAlert: Bool = false) {
        messages.append(ChatMessage(role: role, text: text, usedVision: usedVision, isSafetyAlert: isSafetyAlert))
    }

    private func setPhase(_ newPhase: AssistantPhase) {
        phase = newPhase
        liveStatusMessage = newPhase.accessibilityAnnouncement
    }

    private func announce(_ message: String) {
        liveStatusMessage = message
        UIAccessibility.post(notification: .announcement, argument: message)
    }
}
