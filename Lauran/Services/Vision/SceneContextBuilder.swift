import CoreGraphics
import Foundation

enum SceneContextBuilder {
    private static let vehicleLabels: Set<String> = [
        "car", "truck", "bus", "motorcycle", "train"
    ]

    private static let fastMoverLabels: Set<String> = [
        "bicycle", "motorcycle"
    ]

    private static let personLabels: Set<String> = [
        "person"
    ]

    static func build(
        from detections: [YOLODetection],
        previousVehicleSizes: [String: CGFloat] = [:],
        timestamp: Date = Date()
    ) -> (context: SceneContext, updatedVehicleSizes: [String: CGFloat]) {
        let (crosswalkState, crosswalkDetail) = CrosswalkLabelMapper.walkability(from: detections)
        let objects = groupedObjects(from: detections)
        let personVisible = detections.contains { personLabels.contains(normalized($0.label)) }

        var newVehicleSizes = previousVehicleSizes
        for detection in detections where vehicleLabels.contains(normalized(detection.label)) {
            let key = normalized(detection.label)
            let area = detection.boundingBox.width * detection.boundingBox.height
            newVehicleSizes[key] = max(newVehicleSizes[key] ?? 0, area)
        }

        let hazards = detectHazards(
            detections: detections,
            objects: objects,
            crosswalkState: crosswalkState,
            personVisible: personVisible,
            previousVehicleSizes: previousVehicleSizes,
            currentVehicleSizes: newVehicleSizes
        )

        let summary = buildSummary(objects: objects, crosswalkState: crosswalkState, hazards: hazards)

        let context = SceneContext(
            timestamp: timestamp,
            detections: detections,
            objects: objects,
            hazards: hazards,
            crosswalkState: crosswalkState,
            crosswalkDetail: crosswalkDetail,
            personVisible: personVisible,
            summary: summary
        )

        return (context, newVehicleSizes)
    }

    static func overlayColor(for label: String) -> String {
        let normalized = normalized(label)
        if CrosswalkLabelMapper.overlayColor(for: label) == "walkable" { return "walkable" }
        if CrosswalkLabelMapper.overlayColor(for: label) == "not_walkable" { return "not_walkable" }
        if vehicleLabels.contains(normalized) { return "vehicle" }
        if personLabels.contains(normalized) { return "person" }
        if fastMoverLabels.contains(normalized) { return "fast_mover" }
        if normalized.contains("traffic") { return "signal" }
        return "neutral"
    }

    private static func groupedObjects(from detections: [YOLODetection]) -> [DetectedObject] {
        let grouped = Dictionary(grouping: detections) { normalized($0.label) }
        return grouped.map { label, items in
            let best = items.max(by: { $0.confidence < $1.confidence })!
            let region = region(for: best.boundingBox)
            return DetectedObject(
                label: displayLabel(label),
                count: items.count,
                maxConfidence: best.confidence,
                region: region,
                isInPath: isInPath(best.boundingBox)
            )
        }
        .sorted { $0.maxConfidence > $1.maxConfidence }
    }

    private static func detectHazards(
        detections: [YOLODetection],
        objects: [DetectedObject],
        crosswalkState: WalkabilityState,
        personVisible: Bool,
        previousVehicleSizes: [String: CGFloat],
        currentVehicleSizes: [String: CGFloat]
    ) -> [SafetyEvent] {
        var hazards: [SafetyEvent] = []
        let now = Date()

        let vehiclesInPath = objects.filter { vehicleLabels.contains(normalized($0.label)) && $0.isInPath }
        if !vehiclesInPath.isEmpty {
            let detail = vehiclesInPath.map(\.summary).joined(separator: "; ")
            hazards.append(SafetyEvent(type: .vehicleInPath, detail: detail, timestamp: now))
        }

        for (label, currentSize) in currentVehicleSizes {
            if let previous = previousVehicleSizes[label], currentSize > previous * 1.25, currentSize > 0.04 {
                hazards.append(SafetyEvent(
                    type: .vehicleApproaching,
                    detail: "\(displayLabel(label)) appears to be getting closer.",
                    timestamp: now
                ))
            }
        }

        if personVisible && !vehiclesInPath.isEmpty {
            hazards.append(SafetyEvent(
                type: .pedestrianVehicleConflict,
                detail: "You appear to be walking with \(vehiclesInPath.first!.summary).",
                timestamp: now
            ))
        }

        let fastMovers = objects.filter { fastMoverLabels.contains(normalized($0.label)) && $0.isInPath }
        if !fastMovers.isEmpty {
            hazards.append(SafetyEvent(
                type: .fastMoverNearby,
                detail: fastMovers.map(\.summary).joined(separator: "; "),
                timestamp: now
            ))
        }

        if crosswalkState == .notWalkable {
            hazards.append(SafetyEvent(
                type: .crosswalkNotWalkable,
                detail: "Crosswalk signal indicates do not walk.",
                timestamp: now
            ))
        }

        _ = detections
        return hazards
    }

    private static func buildSummary(
        objects: [DetectedObject],
        crosswalkState: WalkabilityState,
        hazards: [SafetyEvent]
    ) -> String {
        var parts: [String] = []

        if objects.isEmpty {
            parts.append("No objects detected.")
        } else {
            parts.append(objects.prefix(6).map(\.summary).joined(separator: "; "))
        }

        if crosswalkState != .unknown && crosswalkState != .noCrosswalkVisible {
            parts.append("Crosswalk: \(crosswalkState.displayName.lowercased()).")
        }

        if let topHazard = hazards.max(by: { $0.type.severity < $1.type.severity }) {
            parts.append("Top hazard: \(topHazard.detail)")
        }

        return parts.joined(separator: " ")
    }

    private static func region(for box: CGRect) -> SpatialRegion {
        let centerX = box.midX
        let centerY = box.midY
        let area = box.width * box.height

        if area > 0.12 { return .close }
        if centerY < 0.45 && centerX > 0.25 && centerX < 0.75 { return .ahead }
        if centerX < 0.33 { return .left }
        if centerX > 0.67 { return .right }
        if area < 0.02 { return .distant }
        return .unknown
    }

    private static func isInPath(_ box: CGRect) -> Bool {
        let centerX = box.midX
        let centerY = box.midY
        let inHorizontalPath = centerX > 0.2 && centerX < 0.8
        let inLowerFrame = centerY < 0.55
        let largeEnough = box.width * box.height > 0.015
        return inHorizontalPath && inLowerFrame && largeEnough
    }

    private static func normalized(_ label: String) -> String {
        label.lowercased().replacingOccurrences(of: " ", with: "_")
    }

    private static func displayLabel(_ label: String) -> String {
        label.replacingOccurrences(of: "_", with: " ")
    }
}
