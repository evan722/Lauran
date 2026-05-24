import Foundation

enum ChatRole: String, Codable {
    case user
    case assistant
    case system
}

struct ChatMessage: Identifiable, Equatable {
    let id: UUID
    let role: ChatRole
    let text: String
    let timestamp: Date
    let usedVision: Bool
    let isSafetyAlert: Bool

    init(
        id: UUID = UUID(),
        role: ChatRole,
        text: String,
        timestamp: Date = Date(),
        usedVision: Bool = false,
        isSafetyAlert: Bool = false
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
        self.usedVision = usedVision
        self.isSafetyAlert = isSafetyAlert
    }

    var accessibilityDescription: String {
        let prefix: String
        switch role {
        case .user: prefix = "You said"
        case .assistant:
            if isSafetyAlert { prefix = "Safety alert" }
            else if usedVision { prefix = "Lauren said using the camera" }
            else { prefix = "Lauren said" }
        case .system: prefix = "System"
        }
        return "\(prefix): \(text)"
    }
}
