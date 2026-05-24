import Foundation

enum OpenAIError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "OpenAI API key is not configured. Add it to Secrets.plist."
        case .invalidResponse:
            "OpenAI returned an unexpected response."
        case .serverError(let message):
            message
        }
    }
}

struct OpenAIClient {
    private let session: URLSession
    private let apiKey: String

    init(apiKey: String = AppConfiguration.openAIAPIKey, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    func chat(messages: [[String: String]], model: String = AppConfiguration.chatModel) async throws -> String {
        guard !apiKey.isEmpty else { throw OpenAIError.missingAPIKey }

        let body: [String: Any] = [
            "model": model,
            "messages": messages,
            "temperature": 0.4
        ]

        let data = try await post(path: "chat/completions", body: body)
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = json["choices"] as? [[String: Any]],
            let first = choices.first,
            let message = first["message"] as? [String: Any],
            let content = message["content"] as? String
        else {
            throw OpenAIError.invalidResponse
        }

        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func chatStructured(messages: [[String: String]], systemPrompt: String) async throws -> AssistantTurn {
        guard !apiKey.isEmpty else { throw OpenAIError.missingAPIKey }

        var allMessages = [["role": "system", "content": systemPrompt]]
        allMessages.append(contentsOf: messages)

        let body: [String: Any] = [
            "model": AppConfiguration.chatModel,
            "messages": allMessages,
            "temperature": 0.2,
            "response_format": ["type": "json_object"]
        ]

        let data = try await post(path: "chat/completions", body: body)
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = json["choices"] as? [[String: Any]],
            let first = choices.first,
            let message = first["message"] as? [String: Any],
            let content = message["content"] as? String,
            let contentData = content.data(using: .utf8)
        else {
            throw OpenAIError.invalidResponse
        }

        let decoder = JSONDecoder()
        return try decoder.decode(AssistantTurn.self, from: contentData)
    }

    func synthesizeSpeech(text: String, model: String = AppConfiguration.ttsModel, voice: String = AppConfiguration.ttsVoice) async throws -> Data {
        guard !apiKey.isEmpty else { throw OpenAIError.missingAPIKey }

        let body: [String: Any] = [
            "model": model,
            "input": text,
            "voice": voice,
            "response_format": "mp3"
        ]

        return try await post(path: "audio/speech", body: body)
    }

    private func post(path: String, body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/\(path)")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OpenAIError.invalidResponse
        }

        guard (200 ... 299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw OpenAIError.serverError(message)
        }

        return data
    }
}
