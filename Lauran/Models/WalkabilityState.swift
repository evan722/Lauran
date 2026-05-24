import Foundation

enum WalkabilityState: String, Codable, Equatable {
    case unknown
    case notWalkable = "not_walkable"
    case walkable
    case noCrosswalkVisible = "no_crosswalk_visible"

    var displayName: String {
        switch self {
        case .unknown: "Unknown"
        case .notWalkable: "Do not walk"
        case .walkable: "Walkable"
        case .noCrosswalkVisible: "No crosswalk visible"
        }
    }

    var spokenSummary: String {
        switch self {
        case .unknown: "The crosswalk state is not visible or unclear."
        case .notWalkable: "The crosswalk is not walkable yet."
        case .walkable: "The crosswalk is walkable now."
        case .noCrosswalkVisible: "No crosswalk or pedestrian signal is visible."
        }
    }
}

struct VisionUpdate: Equatable {
    let state: WalkabilityState
    let confidence: Double
    let detail: String
    let timestamp: Date

    var structuredContext: String {
        """
        {
          "crosswalk_state": "\(state.rawValue)",
          "confidence": \(String(format: "%.2f", confidence)),
          "detail": "\(detail)",
          "timestamp": "\(ISO8601DateFormatter().string(from: timestamp))"
        }
        """
    }
}
