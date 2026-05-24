import Foundation

enum AppConfiguration {
  /// Add your OpenAI API key to Lauran/Secrets.plist (see Secrets.example.plist).
  nonisolated static var openAIAPIKey: String {
    if let key = secrets["OPENAI_API_KEY"] as? String, !key.isEmpty, key != "YOUR_OPENAI_API_KEY_HERE" {
      return key
    }
    return ProcessInfo.processInfo.environment["OPENAI_API_KEY"] ?? ""
  }

  nonisolated static var isOpenAIConfigured: Bool {
    !openAIAPIKey.isEmpty
  }

  nonisolated static var openWeatherAPIKey: String {
    if let key = secrets["OPENWEATHER_API_KEY"] as? String, !key.isEmpty, key != "YOUR_OPENWEATHER_API_KEY_HERE" {
      return key
    }
    return ProcessInfo.processInfo.environment["OPENWEATHER_API_KEY"] ?? ""
  }

  nonisolated static var isOpenWeatherConfigured: Bool {
    !openWeatherAPIKey.isEmpty
  }

  nonisolated static let chatModel = "gpt-4o-mini"
  nonisolated static let visionModel = "gpt-4o-mini"
  nonisolated static let ttsModel = "tts-1"
  nonisolated static let ttsVoice = "nova"

  nonisolated static let visionIntervalSeconds: TimeInterval = 2.5
  nonisolated static let walkabilityDebounceCount = 3
  nonisolated static let safetyDebounceCount = 3
  nonisolated static let safetyAlertCooldownSeconds: TimeInterval = 15

  /// Bundle resource name for your Core ML YOLO model (CrosswalkYOLO.mlpackage).
  nonisolated static let yoloModelResourceName = "CrosswalkYOLO"
  nonisolated static let yoloConfidenceThreshold: Float = 0.35

  nonisolated private static let secrets: [String: Any] = {
    guard
      let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
      let data = try? Data(contentsOf: url),
      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    else {
      return [:]
    }
    return plist
  }()
}
