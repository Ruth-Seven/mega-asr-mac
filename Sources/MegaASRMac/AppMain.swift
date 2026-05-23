import SwiftUI

@main
struct MegaASRMacApp: App {
    @StateObject private var store = TranscriptStore()
    @StateObject private var transcriber = LiveTranscriber()
    @StateObject private var modelSettings = ModelSettings()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(transcriber)
                .environmentObject(modelSettings)
                .frame(minWidth: 1040, minHeight: 680)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Transcript") {
                    store.createDraft()
                }
                .keyboardShortcut("n", modifiers: [.command])
            }
        }
    }
}
