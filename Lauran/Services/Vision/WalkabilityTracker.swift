import Combine
import Foundation

@MainActor
final class WalkabilityTracker: ObservableObject {
    @Published private(set) var currentState: WalkabilityState = .unknown
    @Published private(set) var lastStableUpdate: VisionUpdate?

    private var pendingState: WalkabilityState?
    private var pendingCount = 0
    private let requiredStableCount: Int

    init(requiredStableCount: Int = AppConfiguration.walkabilityDebounceCount) {
        self.requiredStableCount = requiredStableCount
    }

    func reset() {
        currentState = .unknown
        lastStableUpdate = nil
        pendingState = nil
        pendingCount = 0
    }

    /// Returns a vision update only when the state has stably changed.
    func ingest(_ update: VisionUpdate) -> VisionUpdate? {
        guard update.state != .unknown else { return nil }

        if update.state == pendingState {
            pendingCount += 1
        } else {
            pendingState = update.state
            pendingCount = 1
        }

        guard pendingCount >= requiredStableCount, update.state != currentState else {
            return nil
        }

        currentState = update.state
        lastStableUpdate = update
        pendingState = nil
        pendingCount = 0
        return update
    }
}
