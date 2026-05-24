import Foundation

enum UserIntent: String, Codable, Equatable {
    case general
    case weather
    case visionQuestion = "vision_question"
    case startMonitoring = "start_monitoring"
    case stopMonitoring = "stop_monitoring"
}

enum MonitoringTopic: String, Codable, Equatable {
    case crosswalk
    case vehicles
    case surroundings

    var displayName: String {
        switch self {
        case .crosswalk: "crosswalk"
        case .vehicles: "nearby vehicles"
        case .surroundings: "your surroundings"
        }
    }

    var promptDescription: String {
        switch self {
        case .crosswalk:
            "Watch the crosswalk and pedestrian signal. Alert when it becomes walkable or not walkable."
        case .vehicles:
            "Watch for cars, trucks, buses, and other vehicles getting close or entering the user's path."
        case .surroundings:
            "Watch the general surroundings and alert on meaningful changes (new vehicles, people, or hazards)."
        }
    }
}

struct AssistantTurn: Codable, Equatable {
    let intent: UserIntent
    let monitorTopic: MonitoringTopic?
    let spokenResponse: String
    let needsWeather: Bool

    enum CodingKeys: String, CodingKey {
        case intent
        case monitorTopic = "monitor_topic"
        case spokenResponse = "spoken_response"
        case needsWeather = "needs_weather"
    }

    init(intent: UserIntent, monitorTopic: MonitoringTopic? = nil, spokenResponse: String, needsWeather: Bool = false) {
        self.intent = intent
        self.monitorTopic = monitorTopic
        self.spokenResponse = spokenResponse
        self.needsWeather = needsWeather
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let intentRaw = try container.decode(String.self, forKey: .intent)
        intent = UserIntent(rawValue: intentRaw) ?? .general
        if let topicRaw = try container.decodeIfPresent(String.self, forKey: .monitorTopic) {
            monitorTopic = MonitoringTopic(rawValue: topicRaw)
        } else {
            monitorTopic = nil
        }
        spokenResponse = try container.decode(String.self, forKey: .spokenResponse)
        needsWeather = try container.decodeIfPresent(Bool.self, forKey: .needsWeather) ?? false
    }
}
