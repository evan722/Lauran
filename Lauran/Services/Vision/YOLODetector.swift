import CoreML
import Foundation
import UIKit
import Vision

enum YOLODetectorError: LocalizedError {
    case modelNotFound(String)
    case modelLoadFailed(String)

    var errorDescription: String? {
        switch self {
        case .modelNotFound(let name):
            "YOLO model '\(name)' not found in app bundle. Add CrosswalkYOLO.mlpackage (see YOLO export steps in Settings)."
        case .modelLoadFailed(let message):
            "Failed to load YOLO model: \(message)"
        }
    }
}

final class YOLODetector {
    private let visionModel: VNCoreMLModel
    private let confidenceThreshold: Float

    init(modelURL: URL, confidenceThreshold: Float = AppConfiguration.yoloConfidenceThreshold) throws {
        self.confidenceThreshold = confidenceThreshold

        do {
            let mlModel = try MLModel(contentsOf: modelURL)
            self.visionModel = try VNCoreMLModel(for: mlModel)
        } catch {
            throw YOLODetectorError.modelLoadFailed(error.localizedDescription)
        }
    }

  static func loadFromBundle() throws -> YOLODetector {
        let name = AppConfiguration.yoloModelResourceName

        if let packageURL = Bundle.main.url(forResource: name, withExtension: "mlpackage") {
            return try YOLODetector(modelURL: packageURL)
        }
        if let compiledURL = Bundle.main.url(forResource: name, withExtension: "mlmodelc") {
            return try YOLODetector(modelURL: compiledURL)
        }
        if let modelURL = Bundle.main.url(forResource: name, withExtension: "mlmodel") {
            return try YOLODetector(modelURL: modelURL)
        }

        throw YOLODetectorError.modelNotFound(name)
    }

    func detect(in image: UIImage) throws -> [YOLODetection] {
        guard let cgImage = image.cgImage else { return [] }

        let request = VNCoreMLRequest(model: visionModel)
        request.imageCropAndScaleOption = .scaleFill

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.imageOrientation.cgOrientation, options: [:])
        try handler.perform([request])

        guard let observations = request.results as? [VNRecognizedObjectObservation] else {
            return []
        }

        return observations.compactMap { observation in
            guard
                let topLabel = observation.labels.first,
                topLabel.confidence >= confidenceThreshold
            else {
                return nil
            }

            return YOLODetection(
                label: topLabel.identifier,
                confidence: topLabel.confidence,
                boundingBox: observation.boundingBox
            )
        }
    }
}

private extension UIImage.Orientation {
    var cgOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
