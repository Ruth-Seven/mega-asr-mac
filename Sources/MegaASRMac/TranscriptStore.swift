import Foundation
import AppKit
import UniformTypeIdentifiers

final class TranscriptStore: ObservableObject {
    @Published private(set) var documents: [TranscriptDocument] = []
    @Published var selection: TranscriptDocument.ID?

    private let fileURL: URL
    private let recordingsDirectory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("MegaASRMac", isDirectory: true)
        recordingsDirectory = directory.appendingPathComponent("Recordings", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: recordingsDirectory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("transcripts.json")
        load()
    }

    var selectedDocument: TranscriptDocument? {
        guard let selection else { return documents.first }
        return documents.first { $0.id == selection }
    }

    var folders: [String] {
        Array(Set(documents.map { normalizedFolder($0.folder) })).sorted()
    }

    var tags: [String] {
        Array(Set(documents.flatMap { $0.tags.map(normalizedTag) })).filter { !$0.isEmpty }.sorted()
    }

    func createDraft() {
        var draft = TranscriptDocument.empty()
        draft.title = defaultTitle()
        documents.insert(draft, at: 0)
        selection = draft.id
        save()
    }

    @discardableResult
    func createRecordingDocument(folder: String = "Inbox", tags: String = "") -> URL {
        var draft = TranscriptDocument.empty()
        draft.title = defaultTitle()
        draft.audioFileName = "\(draft.id.uuidString).caf"
        draft.folder = normalizedFolder(folder)
        draft.tags = parseTags(tags)
        documents.insert(draft, at: 0)
        selection = draft.id
        save()
        return audioURL(for: draft)!
    }

    func audioURL(for document: TranscriptDocument) -> URL? {
        guard let audioFileName = document.audioFileName else { return nil }
        return recordingsDirectory.appendingPathComponent(audioFileName)
    }

    func revealSelectedAudio() {
        guard let document = selectedDocument, let url = audioURL(for: document) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func appendLiveText(finalText: String, partialText: String) {
        ensureSelection()
        guard let id = selection, let index = documents.firstIndex(where: { $0.id == id }) else { return }

        let timestamp = DateFormatter.sessionTime.string(from: Date())
        var body = documents[index].body
        if !finalText.isEmpty {
            body += body.isEmpty ? finalText : "\n\(finalText)"
        }
        if !partialText.isEmpty {
            body += body.isEmpty ? "[\(timestamp)] \(partialText)" : "\n[\(timestamp)] \(partialText)"
        }
        documents[index].body = body
        documents[index].updatedAt = Date()
        if documents[index].title.hasPrefix("New Recording") || documents[index].title == "Untitled Transcript" {
            documents[index].title = "Recording \(DateFormatter.shortStamp.string(from: Date()))"
        }
        save()
    }

    func updateSelected(title: String, body: String) {
        guard let id = selection, let index = documents.firstIndex(where: { $0.id == id }) else { return }
        documents[index].title = title.isEmpty ? "Untitled Transcript" : title
        documents[index].body = body
        documents[index].updatedAt = Date()
        save()
    }

    func updateSelectedSummary(_ summaryMarkdown: String) {
        guard let id = selection, let index = documents.firstIndex(where: { $0.id == id }) else { return }
        documents[index].summaryMarkdown = summaryMarkdown
        documents[index].updatedAt = Date()
        save()
    }

    func updateSelectedMetadata(folder: String, tags: String) {
        guard let id = selection else { return }
        updateMetadata(documentID: id, folder: folder, tags: tags)
    }

    func updateMetadata(documentID: TranscriptDocument.ID, folder: String, tags: String) {
        guard let index = documents.firstIndex(where: { $0.id == documentID }) else { return }
        documents[index].folder = normalizedFolder(folder)
        documents[index].tags = parseTags(tags)
        documents[index].updatedAt = Date()
        save()
    }

    func rename(documentID: TranscriptDocument.ID, to title: String) {
        guard let index = documents.firstIndex(where: { $0.id == documentID }) else { return }
        documents[index].title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled Transcript" : title
        documents[index].updatedAt = Date()
        save()
    }

    func delete(documentID: TranscriptDocument.ID) {
        if let document = documents.first(where: { $0.id == documentID }), let url = audioURL(for: document) {
            try? FileManager.default.removeItem(at: url)
        }
        documents.removeAll { $0.id == documentID }
        if selection == documentID {
            selection = documents.first?.id
        }
        save()
    }

    func deleteSelected() {
        guard let id = selection else { return }
        delete(documentID: id)
    }

    func exportSelected() {
        guard let document = selectedDocument else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(document.title).md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            let text = """
            # \(document.title)

            ## Summary

            \(document.summaryMarkdown.isEmpty ? "_No summary yet._" : document.summaryMarkdown)

            ## Transcript

            \(document.body)
            """
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private func ensureSelection() {
        if documents.isEmpty {
            createDraft()
        } else if selection == nil {
            selection = documents.first?.id
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? decoder.decode([TranscriptDocument].self, from: data) else {
            createDraft()
            return
        }
        documents = saved.sorted { $0.updatedAt > $1.updatedAt }
        selection = documents.first?.id
    }

    private func save() {
        guard let data = try? encoder.encode(documents) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func defaultTitle() -> String {
        "New Recording \(DateFormatter.shortStamp.string(from: Date()))"
    }

    private func normalizedFolder(_ folder: String) -> String {
        let trimmed = folder.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Inbox" : trimmed
    }

    private func normalizedTag(_ tag: String) -> String {
        tag.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func parseTags(_ text: String) -> [String] {
        let parts = text
            .split { character in
                character == "," || character == "，" || character == "#"
            }
            .map { normalizedTag(String($0)) }
            .filter { !$0.isEmpty }
        return Array(Set(parts)).sorted()
    }
}

private extension DateFormatter {
    static let shortStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        return formatter
    }()

    static let sessionTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}
