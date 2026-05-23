import Foundation

@MainActor
final class ModelSettings: ObservableObject {
    @Published var provider: String {
        didSet { save() }
    }
    @Published var baseURL: String {
        didSet { save() }
    }
    @Published var model: String {
        didSet { save() }
    }
    @Published var apiKey: String {
        didSet { save() }
    }
    @Published var systemPrompt: String {
        didSet { save() }
    }

    init() {
        provider = UserDefaults.standard.string(forKey: Keys.provider) ?? "DeepSeek"
        baseURL = UserDefaults.standard.string(forKey: Keys.baseURL) ?? "https://api.deepseek.com/v1"
        model = UserDefaults.standard.string(forKey: Keys.model) ?? "deepseek-chat"
        apiKey = UserDefaults.standard.string(forKey: Keys.apiKey) ?? ""
        systemPrompt = UserDefaults.standard.string(forKey: Keys.systemPrompt) ?? Self.defaultSystemPrompt
    }

    func useDeepSeekPreset() {
        provider = "DeepSeek"
        baseURL = "https://api.deepseek.com/v1"
        model = "deepseek-chat"
    }

    func useOpenAICompatiblePreset() {
        provider = "OpenAI-compatible"
        if baseURL.isEmpty {
            baseURL = "https://api.example.com/v1"
        }
    }

    private func save() {
        UserDefaults.standard.set(provider, forKey: Keys.provider)
        UserDefaults.standard.set(baseURL, forKey: Keys.baseURL)
        UserDefaults.standard.set(model, forKey: Keys.model)
        UserDefaults.standard.set(apiKey, forKey: Keys.apiKey)
        UserDefaults.standard.set(systemPrompt, forKey: Keys.systemPrompt)
    }

    private enum Keys {
        static let provider = "model.provider"
        static let baseURL = "model.baseURL"
        static let model = "model.model"
        static let apiKey = "model.apiKey"
        static let systemPrompt = "model.systemPrompt"
    }

    static let defaultSystemPrompt = """
    You summarize audio transcripts into clean Markdown. Use the transcript language unless the user clearly mixed languages.
    Return:
    - A short title
    - Key points
    - Decisions
    - Action items
    - Open questions
    Keep it concise and useful.
    """
}
