import Combine
import Foundation

@MainActor
final class VisionMonitor: ObservableObject {
    @Published private(set) var isMonitoring = false
    @Published private(set) var activeTopic: MonitoringTopic?
    @Published private(set) var lastAnalysisDetail: String = "No analysis yet"

    private let crosswalkTracker = WalkabilityTracker()
    private var onStableChange: ((SceneContext, MonitoringTopic) async -> Void)?
    private var lastVehicleAlertType: SafetyEventType?
    private var surroundingsSignature: String?
    private var surroundingsStableCount = 0
    private let surroundingsRequiredStableCount = 2

    func startMonitoring(topic: MonitoringTopic, onStableChange: @escaping (SceneContext, MonitoringTopic) async -> Void) {
        stopMonitoring()
        isMonitoring = true
        activeTopic = topic
        crosswalkTracker.reset()
        self.onStableChange = onStableChange
    }

    func stopMonitoring() {
        isMonitoring = false
        activeTopic = nil
        onStableChange = nil
        crosswalkTracker.reset()
        lastVehicleAlertType = nil
        surroundingsSignature = nil
        surroundingsStableCount = 0
    }

    func processScene(_ scene: SceneContext) async {
        await handleSceneUpdate(scene)
    }

    private func handleSceneUpdate(_ scene: SceneContext) async {
        guard isMonitoring, let topic = activeTopic, let onStableChange else { return }

        lastAnalysisDetail = scene.summary

        switch topic {
        case .crosswalk:
            let update = VisionUpdate(
                state: scene.crosswalkState,
                confidence: Double(scene.detections.map(\.confidence).max() ?? 0),
                detail: scene.crosswalkDetail,
                timestamp: scene.timestamp
            )
            if crosswalkTracker.ingest(update) != nil {
                await onStableChange(scene, topic)
            }

        case .vehicles:
            let vehicleHazards = scene.hazards.filter {
                $0.type == .vehicleInPath || $0.type == .vehicleApproaching || $0.type == .pedestrianVehicleConflict
            }
            if let hazard = vehicleHazards.max(by: { $0.type.severity < $1.type.severity }),
               hazard.type != lastVehicleAlertType {
                lastVehicleAlertType = hazard.type
                lastAnalysisDetail = hazard.detail
                await onStableChange(scene, topic)
            }

        case .surroundings:
            let signature = scene.summary
            if signature == surroundingsSignature {
                surroundingsStableCount += 1
            } else {
                surroundingsSignature = signature
                surroundingsStableCount = 1
            }
            if surroundingsStableCount >= surroundingsRequiredStableCount {
                surroundingsStableCount = 0
                surroundingsSignature = nil
                await onStableChange(scene, topic)
            }
        }
    }
}
