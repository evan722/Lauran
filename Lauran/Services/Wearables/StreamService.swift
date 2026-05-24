import Combine
import Foundation
import MWDATCamera
import MWDATCore
import UIKit

@MainActor
final class StreamService: ObservableObject {
    @Published private(set) var streamState: String = "Stopped"
    @Published private(set) var previewImage: UIImage?
    @Published private(set) var isStreaming = false
    @Published var errorMessage: String?

    /// Called on every video frame from the glasses (before YOLO / UI updates).
    var onVideoFrame: ((UIImage) -> Void)?

    private let wearables: WearablesInterface
    private let wearablesManager: WearablesManager
    private var deviceSession: DeviceSession?
    private var cameraStream: MWDATCamera.Stream?
    private var stateToken: Any?
    private var frameToken: Any?

    init(wearablesManager: WearablesManager, wearables: WearablesInterface = Wearables.shared) {
        self.wearablesManager = wearablesManager
        self.wearables = wearables
    }

    var canStartStreaming: Bool {
        cameraStream == nil
    }

    func startStream() async {
        errorMessage = nil

        guard let deviceId = await wearablesManager.waitForEligibleDevice() else {
            errorMessage = streamUnavailableMessage()
            return
        }

        let config = StreamConfiguration(
            videoCodec: .raw,
            resolution: .low,
            frameRate: 15
        )
        let selector = wearablesManager.makeDeviceSelector(preferredDevice: deviceId)

        do {
            let deviceSession = try wearables.createSession(deviceSelector: selector)
            try deviceSession.start()

            for await state in deviceSession.stateStream() {
                if state == .started { break }
            }

            guard let stream = try deviceSession.addStream(config: config) else {
                errorMessage = "Could not add camera stream."
                deviceSession.stop()
                return
            }

            self.deviceSession = deviceSession
            self.cameraStream = stream

            stateToken = stream.statePublisher.listen { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    streamState = Self.displayName(for: state)
                    isStreaming = state == .streaming
                }
            }

            frameToken = stream.videoFramePublisher.listen { [weak self] frame in
                guard let image = frame.makeUIImage() else { return }
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    onVideoFrame?(image)
                    previewImage = image
                }
            }

            await stream.start()
            isStreaming = true
            streamState = Self.displayName(for: .streaming)
        } catch {
            errorMessage = Self.userFacingStreamError(error)
            stopStream()
        }
    }

    private func streamUnavailableMessage() -> String {
        if wearablesManager.deviceCount == 0 {
            return "No glasses found. Open Meta AI, connect your glasses, and grant camera permission."
        }
        return "Glasses aren't ready to stream. Wear them, turn on Developer Mode in Meta AI settings, and keep them connected."
    }

    private static func userFacingStreamError(_ error: Error) -> String {
        let description = error.localizedDescription.lowercased()
        if description.contains("no eligible device") {
            return "No eligible glasses available. Wear your glasses, enable Developer Mode in Meta AI, and try again."
        }
        return error.localizedDescription
    }

    func stopStream() {
        Task {
            await cameraStream?.stop()
        }
        deviceSession?.stop()
        cameraStream = nil
        deviceSession = nil
        stateToken = nil
        frameToken = nil
        previewImage = nil
        isStreaming = false
        streamState = "Stopped"
    }

    private static func displayName(for state: StreamState) -> String {
        switch state {
        case .streaming: "Streaming"
        case .starting: "Starting"
        case .stopped: "Stopped"
        case .stopping: "Stopping"
        case .waitingForDevice: "Waiting for glasses"
        case .paused: "Paused"
        @unknown default: "Unknown"
        }
    }
}
