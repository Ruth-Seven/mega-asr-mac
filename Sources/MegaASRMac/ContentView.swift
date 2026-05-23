import SwiftUI
import AVFoundation

struct ContentView: View {
    @EnvironmentObject private var store: TranscriptStore
    @EnvironmentObject private var transcriber: LiveTranscriber
    @EnvironmentObject private var modelSettings: ModelSettings

    @State private var editedTitle = ""
    @State private var editedBody = ""
    @State private var editedSummary = ""
    @State private var editedFolder = "Inbox"
    @State private var editedTags = ""
    @State private var player: AVAudioPlayer?
    @State private var isPlayingAudio = false
    @State private var isAudioPaused = false
    @State private var renamingDocumentID: TranscriptDocument.ID?
    @State private var renameText = ""
    @State private var folderFilter: String?
    @State private var tagFilter: String?
    @State private var showingModelSettings = false
    @State private var isSummarizing = false
    @State private var summaryError: String?

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                libraryFilters
                Divider()
                List(selection: $store.selection) {
                    ForEach(filteredDocuments) { document in
                        Button {
                            store.selection = document.id
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: document.audioFileName == nil ? "doc.text" : "waveform")
                                        .foregroundStyle(.secondary)
                                    Text(document.title)
                                        .font(.headline)
                                        .lineLimit(1)
                                }
                                Text(document.preview)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                HStack(spacing: 6) {
                                    Label(document.folder, systemImage: "folder")
                                    ForEach(document.tags.prefix(3), id: \.self) { tag in
                                        Label(tag, systemImage: "tag")
                                    }
                                }
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                            }
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                beginRename(document)
                            } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            Button {
                                store.selection = document.id
                            } label: {
                                Label("Open", systemImage: "sidebar.left")
                            }
                            Button {
                                folderFilter = document.folder
                                tagFilter = nil
                            } label: {
                                Label("Filter Folder", systemImage: "folder")
                            }
                            Divider()
                            Button(role: .destructive) {
                                store.delete(documentID: document.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .onTapGesture(count: 2) {
                            beginRename(document)
                        }
                        .tag(document.id)
                    }
                }
                .listStyle(.sidebar)

                HStack {
                    Button(action: startRecording) {
                        Label("Record", systemImage: "waveform.badge.plus")
                    }
                    .disabled(transcriber.isRecording)
                    Button(role: .destructive, action: store.deleteSelected) {
                        Label("Delete", systemImage: "trash")
                    }
                    .disabled(store.selectedDocument == nil)
                }
                .buttonStyle(.borderless)
                .padding()
            }
            .navigationSplitViewColumnWidth(min: 280, ideal: 320)
        } detail: {
            VStack(spacing: 0) {
                toolbar
                Divider()
                editor
            }
            .onAppear(perform: syncFromSelection)
            .onChange(of: store.selection) { _ in
                stopSelectedAudio()
                syncFromSelection()
            }
            .onChange(of: transcriber.partialText) { _ in }
            .sheet(isPresented: renameSheetBinding) {
                RenameSheet(
                    title: $renameText,
                    onCancel: { renamingDocumentID = nil },
                    onSave: {
                        if let renamingDocumentID {
                            store.rename(documentID: renamingDocumentID, to: renameText)
                        }
                        renamingDocumentID = nil
                        syncFromSelection()
                    }
                )
            }
        }
    }

    private var libraryFilters: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Library")
                    .font(.headline)
                Spacer()
                Button {
                    folderFilter = nil
                    tagFilter = nil
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
                .buttonStyle(.borderless)
                .help("Show all recordings")
            }

            DisclosureGroup("Folders") {
                VStack(alignment: .leading, spacing: 4) {
                    filterButton(title: "All Recordings", icon: "tray.full", isActive: folderFilter == nil && tagFilter == nil) {
                        folderFilter = nil
                        tagFilter = nil
                    }
                    ForEach(store.folders, id: \.self) { folder in
                        filterButton(title: folder, icon: "folder", isActive: folderFilter == folder && tagFilter == nil) {
                            folderFilter = folder
                            tagFilter = nil
                        }
                    }
                }
            }
            .disclosureGroupStyle(.automatic)

            DisclosureGroup("Tags") {
                VStack(alignment: .leading, spacing: 4) {
                    if store.tags.isEmpty {
                        Text("No tags")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.tags, id: \.self) { tag in
                        filterButton(title: tag, icon: "tag", isActive: tagFilter == tag) {
                            tagFilter = tag
                            folderFilter = nil
                        }
                    }
                }
            }
        }
        .padding(14)
    }

    private func filterButton(title: String, icon: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                Text(title)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(isActive ? Color.accentColor.opacity(0.16) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Mega-ASR Mac")
                    .font(.title2.bold())
                Text(transcriber.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            LevelMeter(level: transcriber.level)
                .frame(width: 140, height: 10)

            Button(action: toggleRecording) {
                Label(transcriber.isRecording ? "Stop" : "Record", systemImage: transcriber.isRecording ? "stop.fill" : "mic.fill")
                    .frame(width: 92)
            }
            .buttonStyle(.borderedProminent)
            .tint(transcriber.isRecording ? .red : .accentColor)

            Button(action: store.exportSelected) {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .disabled(store.selectedDocument == nil)

            Button(action: { showingModelSettings = true }) {
                Label("Model", systemImage: "slider.horizontal.3")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .sheet(isPresented: $showingModelSettings) {
            ModelSettingsSheet(settings: modelSettings) {
                showingModelSettings = false
            }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Title", text: $editedTitle)
                .font(.title.bold())
                .textFieldStyle(.plain)
                .onSubmit(saveEdits)

            HStack(spacing: 12) {
                Label("Folder", systemImage: "folder")
                    .foregroundStyle(.secondary)
                TextField("Inbox", text: $editedFolder)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(saveMetadata)
                    .onChange(of: editedFolder) { _ in saveMetadata() }
                    .frame(maxWidth: 220)
                Label("Tags", systemImage: "tag")
                    .foregroundStyle(.secondary)
                TextField("meeting, client, noisy", text: $editedTags)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(saveMetadata)
                    .onChange(of: editedTags) { _ in saveMetadata() }
            }
            .font(.callout)

            if transcriber.isRecording && !transcriber.partialText.isEmpty {
                Text(transcriber.partialText)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.thinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            audioPanel

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    markdownPanel(
                        title: "Transcript",
                        subtitle: "\(editedBody.count) chars",
                        placeholder: "Transcript will appear here after recognition. You can also type notes manually.",
                        text: $editedBody,
                        onChange: saveEdits
                    )

                    Button(action: generateSummary) {
                        Label(isSummarizing ? "Generating Summary" : "Summary", systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSummarizing || editedBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .frame(maxWidth: .infinity)

                markdownPanel(
                    title: "Summary",
                    subtitle: modelSettings.model,
                    placeholder: "Click Summary under the transcript to generate Markdown.",
                    text: $editedSummary,
                    onChange: saveSummary
                ) {
                    HStack(spacing: 8) {
                        if let summaryError {
                            Text(summaryError)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .padding(24)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func markdownPanel<Actions: View>(
        title: String,
        subtitle: String,
        placeholder: String,
        text: Binding<String>,
        onChange: @escaping () -> Void,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                Spacer()
                actions()
            }

            TextEditor(text: text)
                .font(.system(size: 15, design: .rounded))
                .scrollContentBackground(.hidden)
                .frame(minHeight: 300)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                }
                .overlay {
                    if text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(placeholder)
                            .foregroundStyle(.secondary)
                            .padding(16)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .allowsHitTesting(false)
                    }
                }
                .onChange(of: text.wrappedValue) { _ in onChange() }
        }
        .frame(maxWidth: .infinity)
    }

    private func markdownPanel(
        title: String,
        subtitle: String,
        placeholder: String,
        text: Binding<String>,
        onChange: @escaping () -> Void
    ) -> some View {
        markdownPanel(title: title, subtitle: subtitle, placeholder: placeholder, text: text, onChange: onChange) {
            EmptyView()
        }
    }

    private var audioPanel: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform")
                .font(.title3)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text("Audio File")
                    .font(.headline)
                Text(audioDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button(action: toggleSelectedAudioPlayback) {
                Label(playPauseTitle, systemImage: playPauseIcon)
            }
            .disabled(selectedAudioURL == nil)
            Button(action: stopSelectedAudio) {
                Label("Stop", systemImage: "stop.fill")
            }
            .disabled(!isPlayingAudio && !isAudioPaused)
            Button(action: store.revealSelectedAudio) {
                Label("Show", systemImage: "folder")
            }
            .disabled(selectedAudioURL == nil)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var selectedAudioURL: URL? {
        guard let document = store.selectedDocument else { return nil }
        return store.audioURL(for: document)
    }

    private var filteredDocuments: [TranscriptDocument] {
        store.documents.filter { document in
            if let folderFilter, document.folder != folderFilter {
                return false
            }
            if let tagFilter, !document.tags.contains(tagFilter) {
                return false
            }
            return true
        }
    }

    private var renameSheetBinding: Binding<Bool> {
        Binding(
            get: { renamingDocumentID != nil },
            set: { isPresented in
                if !isPresented {
                    renamingDocumentID = nil
                }
            }
        )
    }

    private var audioDescription: String {
        guard let url = selectedAudioURL else { return "This document has no saved recording yet." }
        return FileManager.default.fileExists(atPath: url.path) ? url.lastPathComponent : "Recording file is missing."
    }

    private var playPauseTitle: String {
        if isPlayingAudio { return "Pause" }
        if isAudioPaused { return "Resume" }
        return "Play"
    }

    private var playPauseIcon: String {
        isPlayingAudio ? "pause.fill" : "play.fill"
    }

    private func toggleRecording() {
        if transcriber.isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        let audioURL = store.createRecordingDocument(folder: folderFilter ?? "Inbox", tags: tagFilter ?? "")
        syncFromSelection()
        transcriber.start(audioURL: audioURL) { finalText in
            store.appendLiveText(finalText: finalText, partialText: "")
            syncFromSelection()
        }
    }

    private func stopRecording() {
        transcriber.stop { text in
            store.appendLiveText(finalText: text, partialText: "")
            syncFromSelection()
        }
        saveEdits()
    }

    private func beginRename(_ document: TranscriptDocument) {
        store.selection = document.id
        renameText = document.title
        renamingDocumentID = document.id
    }

    private func toggleSelectedAudioPlayback() {
        if isPlayingAudio {
            player?.pause()
            isPlayingAudio = false
            isAudioPaused = true
            return
        }

        if isAudioPaused {
            player?.play()
            isPlayingAudio = true
            isAudioPaused = false
            return
        }

        guard let url = selectedAudioURL else { return }
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            player?.play()
            isPlayingAudio = true
            isAudioPaused = false
        } catch {
            NSSound.beep()
        }
    }

    private func stopSelectedAudio() {
        player?.stop()
        player = nil
        isPlayingAudio = false
        isAudioPaused = false
    }

    private func syncFromSelection() {
        guard let document = store.selectedDocument else {
            editedTitle = ""
            editedBody = ""
            return
        }
        editedTitle = document.title
        editedBody = document.body
        editedSummary = document.summaryMarkdown
        editedFolder = document.folder
        editedTags = document.tags.joined(separator: ", ")
    }

    private func saveEdits() {
        store.updateSelected(title: editedTitle, body: editedBody)
    }

    private func saveMetadata() {
        store.updateSelectedMetadata(folder: editedFolder, tags: editedTags)
    }

    private func saveSummary() {
        store.updateSelectedSummary(editedSummary)
    }

    private func generateSummary() {
        summaryError = nil
        isSummarizing = true
        let client = SummaryClient(
            baseURL: modelSettings.baseURL,
            apiKey: modelSettings.apiKey,
            model: modelSettings.model,
            systemPrompt: modelSettings.systemPrompt
        )
        let title = editedTitle
        let transcript = editedBody
        Task {
            do {
                let summary = try await client.summarize(title: title, transcript: transcript)
                await MainActor.run {
                    editedSummary = summary
                    store.updateSelectedSummary(summary)
                    isSummarizing = false
                }
            } catch {
                await MainActor.run {
                    summaryError = error.localizedDescription
                    isSummarizing = false
                }
            }
        }
    }
}

private struct ModelSettingsSheet: View {
    @ObservedObject var settings: ModelSettings
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Model Settings")
                    .font(.title2.bold())
                Spacer()
                Button("Done", action: onDone)
                    .keyboardShortcut(.defaultAction)
            }

            HStack {
                Button {
                    settings.useDeepSeekPreset()
                } label: {
                    Label("DeepSeek", systemImage: "bolt")
                }
                Button {
                    settings.useOpenAICompatiblePreset()
                } label: {
                    Label("Custom", systemImage: "network")
                }
            }

            Form {
                TextField("Provider", text: $settings.provider)
                TextField("Base URL", text: $settings.baseURL)
                TextField("Model", text: $settings.model)
                SecureField("API Key", text: $settings.apiKey)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Summary Prompt")
                        .foregroundStyle(.secondary)
                    TextEditor(text: $settings.systemPrompt)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(height: 120)
                        .padding(6)
                        .background(Color(nsColor: .controlBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(24)
        .frame(width: 560)
    }
}

private struct RenameSheet: View {
    @Binding var title: String
    var onCancel: () -> Void
    var onSave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Rename Recording")
                .font(.title2.bold())
            TextField("Name", text: $title)
                .textFieldStyle(.roundedBorder)
                .onSubmit(onSave)
            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                Button("Save", action: onSave)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 360)
    }
}

private struct LevelMeter: View {
    var level: Float

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.16))
                Capsule()
                    .fill(level > 0.72 ? Color.red : Color.green)
                    .frame(width: proxy.size.width * CGFloat(level))
            }
        }
        .accessibilityLabel("Input level")
    }
}
