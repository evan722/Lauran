import Foundation

enum SpatialRegion: String, Codable, Equatable {
    case ahead
    case left
    case right
    case close
    case distant
    case unknown

    var displayName: String {
        switch self {
        case .ahead: "ahead in your path"
        case .left: "to your left"
        case .right: "to your right"
        case .close: "very close"
        case .distant: "in the distance"
        case .unknown: "nearby"
        }
    }
}

struct DetectedObject: Equatable {
    let label: String
    let count: Int
    let maxConfidence: Float
    let region: SpatialRegion
    let isInPath: Bool

    var summary: String {
        let confidence = Int(maxConfidence * 100)
        if count == 1 {
            return "\(label) (\(confidence)% confidence, \(region.displayName))"
        }
        return "\(count) \(label)s (up to \(confidence)% confidence, \(region.displayName))"
    }
}

enum SafetyEventType: String, Codable, Equatable {
    case vehicleApproaching = "vehicle_approaching"
    case vehicleInPath = "vehicle_in_path"
    case fastMoverNearby = "fast_mover_nearby"
    case pedestrianVehicleConflict = "pedestrian_vehicle_conflict"
    case crosswalkNotWalkable = "crosswalk_not_walkable"
    case crosswalkWalkable = "crosswalk_walkable"

    var severity: Int {
        switch self {
        case .vehicleApproaching, .vehicleInPath, .pedestrianVehicleConflict: 3
        case .fastMoverNearby: 2
        case .crosswalkNotWalkable: 2
        case .crosswalkWalkable: 1
        }
    }
}

struct SafetyEvent: Equatable {
    let type: SafetyEventType
    let detail: String
    let timestamp: Date

    var alertPrompt: String {
        """
        Safety event detected while the user is walking with smart glasses.
        Event: \(type.rawValue)
        Detail: \(detail)
        Give one urgent spoken warning (1 sentence). Be direct and calm.
        """
    }
}

struct SceneContext: Equatable {
    let timestamp: Date
    let detections: [YOLODetection]
    let objects: [DetectedObject]
    let hazards: [SafetyEvent]
    let crosswalkState: WalkabilityState
    let crosswalkDetail: String
    let personVisible: Bool
    let summary: String

    var gptContextBlock: String {
        """
        scene_timestamp: \(ISO8601DateFormatter().string(from: timestamp))
        scene_summary: \(summary)
        crosswalk_state: \(crosswalkState.rawValue)
        crosswalk_detail: \(crosswalkDetail)
        person_visible: \(personVisible)
        objects: [\(objects.map { "\"\($0.summary)\"" }.joined(separator: ", "))]
        active_hazards: [\(hazards.map { "\"\($0.type.rawValue): \($0.detail)\"" }.joined(separator: ", "))]
        """
    }

    static let empty = SceneContext(
        timestamp: Date(),
        detections: [],
        objects: [],
        hazards: [],
        crosswalkState: .unknown,
        crosswalkDetail: "No scene data yet.",
        personVisible: false,
        summary: "No objects detected."
    )
}
