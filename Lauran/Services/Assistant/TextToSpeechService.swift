import AVFoundation
import Combine

@MainActor
final class TextToSpeechService: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isSpeaking = false

    private var player: AVAudioPlayer?
    private var finishContinuation: CheckedContinuation<Void, Error>?

    func speak(text: String, using openAI: OpenAIClient) async throws {
        stop()

        let audioData = try await openAI.synthesizeSpeech(text: text)
        try await play(data: audioData)
    }

    func speakLocally(text: String) async throws {
        stop()

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate

        let synthesizer = AVSpeechSynthesizer()
        isSpeaking = true

        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + estimatedDuration(for: text)) {
                self.isSpeaking = false
                continuation.resume()
            }
            synthesizer.speak(utterance)
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isSpeaking = false
        finishContinuation?.resume()
        finishContinuation = nil
    }

    private func play(data: Data) async throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try session.setActive(true)

        player = try AVAudioPlayer(data: data)
        player?.delegate = self
        isSpeaking = true
        player?.play()

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            finishContinuation = continuation
        }
    }

    private func estimatedDuration(for text: String) -> TimeInterval {
        max(1.5, Double(text.count) * 0.05)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isSpeaking = false
            self.finishContinuation?.resume()
            self.finishContinuation = nil
        }
    }
}
