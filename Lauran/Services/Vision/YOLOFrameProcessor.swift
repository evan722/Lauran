import Combine
import Foundation
import UIKit

@MainActor
final class YOLOFrameProcessor: ObservableObject {
    @Published private(set) var detections: [YOLODetection] = []
    @Published private(set) var latestResult: FrameDetectionResult?
    @Published private(set) var latestSceneContext: SceneContext = .empty
    @Published private(set) var isRunning = false
    @Published private(set) var isModelLoaded = false
    @Published private(set) var statusMessage = "YOLO model not loaded."
    @Published private(set) var processedFrameCount = 0
    @Published private(set) var droppedFrameCount = 0

    var onSceneContext: ((SceneContext) -> Void)?

    private var detector: YOLODetector?
    private let inferenceQueue = DispatchQueue(label: "com.lauran.yolo.inference", qos: .userInitiated)
    private var isProcessing = false
    private var pendingImage: UIImage?
    private var vehicleSizes: [String: CGFloat] = [:]

    func loadModel() {
        do {
            detector = try YOLODetector.loadFromBundle()
            isModelLoaded = true
            statusMessage = "Scene detection active on livestream frames."
        } catch {
            detector = nil
            isModelLoaded = false
            statusMessage = error.localizedDescription
        }
    }

    func start() {
        isRunning = true
        if !isModelLoaded {
            loadModel()
        }
    }

    func stop() {
        isRunning = false
        pendingImage = nil
        detections = []
        latestResult = nil
        latestSceneContext = .empty
        vehicleSizes = [:]
    }

    func processFrame(_ image: UIImage) {
        guard isRunning, isModelLoaded, let detector else { return }

        if isProcessing {
            pendingImage = image
            droppedFrameCount += 1
            return
        }

        isProcessing = true
        runInference(on: image, using: detector)
    }

    private func runInference(on image: UIImage, using detector: YOLODetector) {
        inferenceQueue.async { [weak self] in
            do {
                let detections = try detector.detect(in: image)
                Task { @MainActor [weak self] in
                    self?.applyDetections(detections)
                }
            } catch {
                Task { @MainActor [weak self] in
                    self?.failInference(error)
                }
            }
        }
    }

    private func applyDetections(_ detections: [YOLODetection]) {
        let built = SceneContextBuilder.build(
            from: detections,
            previousVehicleSizes: vehicleSizes,
            timestamp: Date()
        )
        vehicleSizes = built.updatedVehicleSizes
        let scene = built.context

        self.detections = detections
        latestSceneContext = scene
        latestResult = FrameDetectionResult(
            detections: detections,
            walkability: scene.crosswalkState,
            detail: scene.crosswalkDetail,
            timestamp: scene.timestamp
        )
        processedFrameCount += 1
        onSceneContext?(scene)

        if let pending = pendingImage {
            pendingImage = nil
            guard let detector else {
                isProcessing = false
                return
            }
            runInference(on: pending, using: detector)
            return
        }

        isProcessing = false
    }

    private func failInference(_ error: Error) {
        statusMessage = error.localizedDescription
        pendingImage = nil
        isProcessing = false
    }
}
