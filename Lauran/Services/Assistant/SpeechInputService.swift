import AVFoundation
import Combine
import Speech

enum SpeechInputError: LocalizedError {
    case notAuthorized
    case unavailable
    case noSpeechDetected

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            "Microphone and speech recognition permission are required."
        case .unavailable:
            "Speech recognition is unavailable on this device."
        case .noSpeechDetected:
            "No speech was detected. Try again."
        }
    }
}

@MainActor
final class SpeechInputService: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var authorizationStatus: String = "Unknown"

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var finishContinuation: CheckedContinuation<String, Error>?

    func requestAuthorization() async -> Bool {
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        let micGranted: Bool
        if #available(iOS 17.0, *) {
            micGranted = await AVAudioApplication.requestRecordPermission()
        } else {
            micGranted = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }

        let authorized = speechStatus == .authorized && micGranted
        authorizationStatus = authorized ? "Authorized" : "Not authorized"
        return authorized
    }

    func startListening() throws {
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            throw SpeechInputError.unavailable
        }

        stopListening()

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else { throw SpeechInputError.unavailable }
        recognitionRequest.shouldReportPartialResults = false

        recognitionTask = speechRecognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }

                if let error {
                    self.finishContinuation?.resume(throwing: error)
                    self.finishContinuation = nil
                    self.cleanupAudio()
                    self.isListening = false
                    return
                }

                guard let result, result.isFinal else { return }

                let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    self.finishContinuation?.resume(throwing: SpeechInputError.noSpeechDetected)
                } else {
                    self.finishContinuation?.resume(returning: text)
                }
                self.finishContinuation = nil
                self.cleanupAudio()
                self.isListening = false
            }
        }

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            recognitionRequest.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()
        isListening = true
    }

    func stopListeningAndTranscribe() async throws -> String {
        guard isListening else { throw SpeechInputError.unavailable }

        return try await withCheckedThrowingContinuation { continuation in
            finishContinuation = continuation
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
            recognitionRequest?.endAudio()
        }
    }

    func cancelListening() {
        finishContinuation?.resume(throwing: SpeechInputError.noSpeechDetected)
        finishContinuation = nil
        cleanupAudio()
        isListening = false
    }

    private func stopListening() {
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        cleanupAudio()
        isListening = false
    }

    private func cleanupAudio() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
