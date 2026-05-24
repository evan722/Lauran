import Foundation

enum CrosswalkLabelMapper {
    /// Maps YOLO class labels to walkability. Customize when you train your own model.
    static func walkability(from detections: [YOLODetection]) -> (WalkabilityState, String) {
        guard !detections.isEmpty else {
            return (.noCrosswalkVisible, "No crosswalk or signal detected.")
        }

        let sorted = detections.sorted { $0.confidence > $1.confidence }
        guard let best = sorted.first else {
            return (.unknown, "Detections present but unreadable.")
        }

        let label = best.label.lowercased()

        if matches(label, anyOf: ["walk", "walking", "walkable", "go", "pedestrian_walk"]) {
            return (.walkable, "Detected walk signal (\(best.displayLabel)).")
        }

        if matches(label, anyOf: ["dont_walk", "don't_walk", "do_not_walk", "stop", "not_walkable", "wait", "hand"]) {
            return (.notWalkable, "Detected do-not-walk signal (\(best.displayLabel)).")
        }

        if matches(label, anyOf: ["crosswalk", "crosswalk_lines", "zebra_crossing"]) {
            return (.unknown, "Crosswalk visible; signal state unclear (\(best.displayLabel)).")
        }

        if matches(label, anyOf: ["traffic light", "traffic_light", "pedestrian_signal", "signal"]) {
            return (.unknown, "Signal detected; state unclear (\(best.displayLabel)).")
        }

        return (.unknown, "Detected \(best.displayLabel).")
    }

    static func overlayColor(for label: String) -> String {
        let normalized = label.lowercased()
        if matches(normalized, anyOf: ["walk", "walking", "walkable", "go", "pedestrian_walk"]) {
            return "walkable"
        }
        if matches(normalized, anyOf: ["dont_walk", "don't_walk", "do_not_walk", "stop", "not_walkable", "wait", "hand"]) {
            return "not_walkable"
        }
        return "neutral"
    }

    private static func matches(_ label: String, anyOf tokens: [String]) -> Bool {
        tokens.contains { label.contains($0) || label.replacingOccurrences(of: " ", with: "_") == $0 }
    }
}
