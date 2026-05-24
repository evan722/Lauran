import Combine
import SwiftUI

@MainActor
final class AppDependencies: ObservableObject {
    let authService: AuthService
    let wearablesManager: WearablesManager
    let streamService: StreamService
    let yoloProcessor: YOLOFrameProcessor
    let speechInputService: SpeechInputService
    let speechOutputService: TextToSpeechService
    let openAIClient: OpenAIClient
    let visionMonitor: VisionMonitor
    let safetyMonitor: SafetyMonitor
    let weatherService: WeatherService
    let locationService: LocationService
    let conversationCoordinator: ConversationCoordinator

    private var cancellables = Set<AnyCancellable>()

    init() {
        let authService = AuthService()
        let wearablesManager = WearablesManager()
        let streamService = StreamService(wearablesManager: wearablesManager)
        let yoloProcessor = YOLOFrameProcessor()
        let speechInputService = SpeechInputService()
        let speechOutputService = TextToSpeechService()
        let openAIClient = OpenAIClient()
        let visionMonitor = VisionMonitor()
        let safetyMonitor = SafetyMonitor()
        let weatherService = WeatherService()
        let locationService = LocationService()
        let intentRouter = IntentRouter(openAI: openAIClient)
        let conversationCoordinator = ConversationCoordinator(
            openAI: openAIClient,
            speechInput: speechInputService,
            speechOutput: speechOutputService,
            visionMonitor: visionMonitor,
            safetyMonitor: safetyMonitor,
            streamService: streamService,
            yoloProcessor: yoloProcessor,
            intentRouter: intentRouter,
            weatherService: weatherService,
            locationService: locationService
        )

        self.authService = authService
        self.wearablesManager = wearablesManager
        self.streamService = streamService
        self.yoloProcessor = yoloProcessor
        self.speechInputService = speechInputService
        self.speechOutputService = speechOutputService
        self.openAIClient = openAIClient
        self.visionMonitor = visionMonitor
        self.safetyMonitor = safetyMonitor
        self.weatherService = weatherService
        self.locationService = locationService
        self.conversationCoordinator = conversationCoordinator

        streamService.onVideoFrame = { image in
            yoloProcessor.processFrame(image)
        }

        authService.start()
        bind(authService)
        bind(wearablesManager)
        bind(streamService)
        bind(yoloProcessor)
        bind(conversationCoordinator)
        bind(visionMonitor)
        bind(safetyMonitor)
    }

    func bootstrap() {
        authService.configureGoogleSignIn()
        wearablesManager.startObserving()
        yoloProcessor.loadModel()
        locationService.requestAuthorization()

        #if DEBUG && targetEnvironment(simulator)
        wearablesManager.enableMockDeviceForTesting()
        #endif

        Task {
            await wearablesManager.refreshConnection()
        }
    }

    private func bind(_ object: some ObservableObject) {
        object.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }
}
