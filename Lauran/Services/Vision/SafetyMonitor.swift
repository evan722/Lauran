import Combine
import Foundation

@MainActor
final class SafetyMonitor: ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var lastAlertDetail: String = "No safety alerts yet."

    private var onAlert: ((SafetyEvent, SceneContext) async -> Void)?
    private var vehicleSizes: [String: CGFloat] = [:]
    private var lastAlertTimes: [SafetyEventType: Date] = [:]
    private var pendingEvents: [SafetyEventType: (event: SafetyEvent, count: Int)] = [:]

    func start(onAlert: @escaping (SafetyEvent, SceneContext) async -> Void) {
        guard AssistantSettings.proactiveSafetyEnabled else { return }
        stop()
        isActive = true
        self.onAlert = onAlert
        vehicleSizes = [:]
        lastAlertTimes = [:]
        pendingEvents = [:]
    }

    func stop() {
        isActive = false
        onAlert = nil
        vehicleSizes = [:]
        pendingEvents = [:]
    }

    func ingest(scene: SceneContext) async {
        guard isActive, let onAlert else { return }

        let (built, updatedSizes) = SceneContextBuilder.build(
            from: scene.detections,
            previousVehicleSizes: vehicleSizes,
            timestamp: scene.timestamp
        )
        vehicleSizes = updatedSizes

        guard let strongest = built.hazards.max(by: { $0.type.severity < $1.type.severity }) else {
            pendingEvents = [:]
            return
        }

        guard strongest.type.severity >= 2 else { return }

        if let last = lastAlertTimes[strongest.type],
           Date().timeIntervalSince(last) < AppConfiguration.safetyAlertCooldownSeconds {
            return
        }

        if var pending = pendingEvents[strongest.type] {
            pending.count += 1
            pendingEvents[strongest.type] = pending
        } else {
            pendingEvents[strongest.type] = (strongest, 1)
        }

        guard pendingEvents[strongest.type]?.count ?? 0 >= AppConfiguration.safetyDebounceCount else {
            return
        }

        lastAlertTimes[strongest.type] = Date()
        pendingEvents[strongest.type] = nil
        lastAlertDetail = strongest.detail
        await onAlert(strongest, built)
    }
}
