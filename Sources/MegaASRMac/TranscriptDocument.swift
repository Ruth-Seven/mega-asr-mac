import Foundation

struct TranscriptDocument: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var audioFileName: String?
    var folder: String
    var tags: [String]
    var body: String
    var summaryMarkdown: String

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case createdAt
        case updatedAt
        case audioFileName
        case folder
        case tags
        case body
        case summaryMarkdown
    }

    init(
        id: UUID,
        title: String,
        createdAt: Date,
        updatedAt: Date,
        audioFileName: String?,
        folder: String,
        tags: [String],
        body: String,
        summaryMarkdown: String
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.audioFileName = audioFileName
        self.folder = folder
        self.tags = tags
        self.body = body
        self.summaryMarkdown = summaryMarkdown
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        audioFileName = try container.decodeIfPresent(String.self, forKey: .audioFileName)
        folder = try container.decodeIfPresent(String.self, forKey: .folder) ?? "Inbox"
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        body = try container.decode(String.self, forKey: .body)
        summaryMarkdown = try container.decodeIfPresent(String.self, forKey: .summaryMarkdown) ?? ""
    }

    var preview: String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "No transcript yet" : String(trimmed.prefix(120))
    }

    static func empty() -> TranscriptDocument {
        let now = Date()
        return TranscriptDocument(
            id: UUID(),
            title: "Untitled Transcript",
            createdAt: now,
            updatedAt: now,
            audioFileName: nil,
            folder: "Inbox",
            tags: [],
            body: "",
            summaryMarkdown: ""
        )
    }
}
