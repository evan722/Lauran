import CoreGraphics
import Foundation

struct YOLODetection: Identifiable, Equatable {
    let id: UUID
    let label: String
    let confidence: Float
    /// Normalized Vision coordinates (origin bottom-left).
    let boundingBox: CGRect

    init(id: UUID = UUID(), label: String, confidence: Float, boundingBox: CGRect) {
        self.id = id
        self.label = label
        self.confidence = confidence
        self.boundingBox = boundingBox
    }

    var displayLabel: String {
        "\(label) \(Int(confidence * 100))%"
    }
}

struct FrameDetectionResult: Equatable {
    let detections: [YOLODetection]
    let walkability: WalkabilityState
    let detail: String
    let timestamp: Date

    var visionUpdate: VisionUpdate {
        VisionUpdate(
            state: walkability,
            confidence: Double(topConfidence),
            detail: detail,
            timestamp: timestamp
        )
    }

    private var topConfidence: Float {
        detections.map(\.confidence).max() ?? 0
    }
}
