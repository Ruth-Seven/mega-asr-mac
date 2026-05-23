import Foundation

enum SummaryClientError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case emptyTranscript
    case emptyResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "API key is missing. Open Model Settings and configure it first."
        case .invalidURL:
            return "Model base URL is invalid."
        case .emptyTranscript:
            return "Transcript is empty."
        case .emptyResponse:
            return "The model returned an empty response."
        case .server(let message):
            return message
        }
    }
}

struct SummaryClient {
    var baseURL: String
    var apiKey: String
    var model: String
    var systemPrompt: String

    func summarize(title: String, transcript: String) async throws -> String {
        let trimmedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SummaryClientError.missingAPIKey
        }
        guard !trimmedTranscript.isEmpty else {
            throw SummaryClientError.emptyTranscript
        }
        guard let endpoint = URL(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/chat/completions") else {
            throw SummaryClientError.invalidURL
        }

        let payload = ChatRequest(
            model: model,
            messages: [
                ChatMessage(role: "system", content: systemPrompt),
                ChatMessage(role: "user", content: """
                Summarize this transcript as Markdown.

                Recording title: \(title)

                Transcript:
                \(trimmedTranscript)
                """)
            ],
            temperature: 0.2
        )

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = String(data: data, encoding: .utf8) ?? "Model request failed with HTTP \(http.statusCode)."
            throw SummaryClientError.server(message)
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines), !content.isEmpty else {
            throw SummaryClientError.emptyResponse
        }
        return content
    }
}

private struct ChatRequest: Encodable {
    var model: String
    var messages: [ChatMessage]
    var temperature: Double
}

private struct ChatMessage: Codable {
    var role: String
    var content: String
}

private struct ChatResponse: Decodable {
    var choices: [Choice]

    struct Choice: Decodable {
        var message: ChatMessage
    }
}
