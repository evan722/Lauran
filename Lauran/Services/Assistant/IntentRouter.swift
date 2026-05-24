import Foundation

struct IntentRouter {
    private let openAI: OpenAIClient

    init(openAI: OpenAIClient) {
        self.openAI = openAI
    }

    func route(
        transcript: String,
        sceneContext: SceneContext?,
        streamActive: Bool,
        chatHistory: [[String: String]]
    ) async throws -> AssistantTurn {
        var messages = chatHistory
        messages.append(["role": "user", "content": SystemPrompt.routingUserMessage(
            transcript: transcript,
            sceneContext: sceneContext,
            streamActive: streamActive
        )])

        return try await openAI.chatStructured(messages: messages, systemPrompt: SystemPrompt.routing)
    }

    func respondWithWeather(
        transcript: String,
        weather: WeatherSnapshot,
        chatHistory: [[String: String]]
    ) async throws -> String {
        var messages = chatHistory
        messages.append([
            "role": "user",
            "content": """
            User asked: "\(transcript)"
            Weather data (use this, do not invent):
            \(weather.gptContextBlock)

            Give a short spoken weather answer (1-2 sentences).
            """
        ])
        return try await openAI.chat(messages: messages + [["role": "system", "content": SystemPrompt.assistant]])
    }

    func respondToVisionQuestion(
        transcript: String,
        sceneContext: SceneContext,
        chatHistory: [[String: String]]
    ) async throws -> String {
        var messages = chatHistory
        messages.append([
            "role": "user",
            "content": """
            User asked: "\(transcript)"

            Current scene from smart glasses (only use this vision data, do not invent):
            \(sceneContext.gptContextBlock)

            Answer based on what is visible. If unclear, say so briefly.
            """
        ])
        return try await openAI.chat(messages: messages + [["role": "system", "content": SystemPrompt.assistant]])
    }

    func phraseSafetyAlert(
        event: SafetyEvent,
        sceneContext: SceneContext?,
        chatHistory: [[String: String]]
    ) async throws -> String {
        var messages = chatHistory
        var content = event.alertPrompt
        if let sceneContext {
            content += "\n\nScene context:\n\(sceneContext.gptContextBlock)"
        }
        messages.append(["role": "user", "content": content])
        return try await openAI.chat(messages: messages + [["role": "system", "content": SystemPrompt.safetyAlert]])
    }
}
