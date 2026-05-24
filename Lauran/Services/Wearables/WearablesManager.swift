import Combine
import Foundation
import MWDATCore

@MainActor
final class WearablesManager: ObservableObject {
    @Published private(set) var registrationState: String = "Checking…"
    @Published private(set) var cameraPermission: String = "Unknown"
    @Published private(set) var deviceCount = 0
    @Published private(set) var deviceIdentifiers: [DeviceIdentifier] = []
    @Published private(set) var activeDeviceID: DeviceIdentifier?
    @Published private(set) var statusMessage: String = "Wearables not configured"
    @Published var errorMessage: String?

    private let wearables = Wearables.shared
    private var observationTasks: [Task<Void, Never>] = []
    private var autoDeviceSelector: AutoDeviceSelector?

    var isRegistered: Bool {
        registrationState.lowercased().contains("registered")
    }

    var hasCameraPermission: Bool {
        cameraPermission.lowercased().contains("granted")
    }

    var canStartStream: Bool {
        activeDeviceID != nil || !deviceIdentifiers.isEmpty
    }

    func startObserving() {
        stopObserving()

        let selector = AutoDeviceSelector(wearables: wearables)
        autoDeviceSelector = selector

        observationTasks.append(Task {
            for await state in wearables.registrationStateStream() {
                await MainActor.run {
                    self.registrationState = Self.displayName(for: state)
                    self.updateStatusMessage()
                }
            }
        })

        observationTasks.append(Task {
            for await devices in wearables.devicesStream() {
                await MainActor.run {
                    self.deviceCount = devices.count
                    self.deviceIdentifiers = devices
                    self.updateStatusMessage()
                }
            }
        })

        observationTasks.append(Task {
            for await activeId in selector.activeDeviceStream() {
                await MainActor.run {
                    self.activeDeviceID = activeId
                    self.updateStatusMessage()
                }
            }
        })
    }

    /// Waits until AutoDeviceSelector picks a connected, compatible device.
    func waitForEligibleDevice(timeoutSeconds: TimeInterval = 15) async -> DeviceIdentifier? {
        if let activeDeviceID {
            return activeDeviceID
        }

        guard let selector = autoDeviceSelector else {
            return deviceIdentifiers.first
        }

        if let active = selector.activeDevice {
            activeDeviceID = active
            return active
        }

        return await withTaskGroup(of: DeviceIdentifier?.self) { group in
            group.addTask {
                for await activeId in selector.activeDeviceStream() {
                    if let activeId {
                        return activeId
                    }
                }
                return nil
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(timeoutSeconds))
                return nil
            }

            defer { group.cancelAll() }
            let result = await group.next() ?? nil
            if let result {
                activeDeviceID = result
            }
            return result ?? deviceIdentifiers.first
        }
    }

    func makeDeviceSelector(preferredDevice: DeviceIdentifier) -> DeviceSelector {
        if let autoDeviceSelector {
            return autoDeviceSelector
        }
        return SpecificDeviceSelector(device: preferredDevice)
    }

    func stopObserving() {
        observationTasks.forEach { $0.cancel() }
        observationTasks.removeAll()
    }

    func register() async {
        errorMessage = nil
        do {
            try await wearables.startRegistration()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshCameraPermission() async {
        do {
            let status = try await wearables.checkPermissionStatus(.camera)
            cameraPermission = Self.displayName(for: status)
            updateStatusMessage()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func requestCameraPermission() async {
        errorMessage = nil
        do {
            let status = try await wearables.requestPermission(.camera)
            cameraPermission = Self.displayName(for: status)
            updateStatusMessage()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshConnection() async {
        errorMessage = nil
        await refreshCameraPermission()
        updateStatusMessage()
    }

    func handleURL(_ url: URL) async {
        do {
            _ = try await wearables.handleUrl(url)
            await refreshConnection()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func updateStatusMessage() {
        if isRegistered, hasCameraPermission, activeDeviceID != nil {
            statusMessage = "Glasses ready. You can start the livestream."
        } else if isRegistered, hasCameraPermission, deviceCount > 0 {
            statusMessage = "Glasses found but not connected. Wear them and enable Developer Mode in Meta AI."
        } else if !isRegistered {
            statusMessage = "Register Lauran with Meta AI to connect your glasses."
        } else if !hasCameraPermission {
            statusMessage = "Camera permission is required for livestreaming."
        } else if deviceCount == 0 {
            statusMessage = """
            No glasses detected. In Meta AI: confirm your glasses are paired and connected, enable Developer Mode under glasses settings, and select Lauran's release channel if prompted.
            """
        } else {
            statusMessage = "Finish setup to start livestreaming."
        }
    }

    private static func displayName(for state: RegistrationState) -> String {
        switch state {
        case .registered: "Registered"
        case .available: "Available"
        case .registering: "Registering"
        case .unavailable: "Unavailable"
        @unknown default: "Unknown"
        }
    }

    private static func displayName(for status: PermissionStatus) -> String {
        switch status {
        case .granted: "Granted"
        case .denied: "Denied"
        @unknown default: "Unknown"
        }
    }
}

#if DEBUG
import MWDATMockDevice

extension WearablesManager {
    func enableMockDeviceForTesting() {
        let mockDeviceKit = MockDeviceKit.shared
        mockDeviceKit.enable()
        let mockDevice = mockDeviceKit.pairRaybanMeta()
        mockDevice.powerOn()
        mockDevice.unfold()
        mockDevice.don()
        mockDeviceKit.permissions.set(.camera, .granted)
    }
}
#endif
