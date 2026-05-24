import Foundation

enum AssistantPhase: String, Equatable {
    case idle
    case listening
    case processing
    case acknowledging
    case monitoring
    case alerting

    var displayName: String {
        switch self {
        case .idle: "Ready"
        case .listening: "Listening"
        case .processing: "Processing"
        case .acknowledging: "Responding"
        case .monitoring: "Watching"
        case .alerting: "Updating you"
        }
    }

    var accessibilityAnnouncement: String {
        switch self {
        case .idle: "Ready for your next question."
        case .listening: "Listening for your question."
        case .processing: "Processing your request."
        case .acknowledging: "Assistant is responding."
        case .monitoring: "Watching the crosswalk."
        case .alerting: "Lauren is updating you."
        }
    }
}

enum MonitoringIntent: Equatable {
    case topic(MonitoringTopic)
    case none

    var topic: MonitoringTopic? {
        if case .topic(let topic) = self { return topic }
        return nil
    }
}
