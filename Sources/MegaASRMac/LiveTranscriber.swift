import Foundation
import AVFoundation
import Speech

@MainActor
final class LiveTranscriber: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var partialText = ""
    @Published private(set) var status = "Ready"
    @Published private(set) var level: Float = 0

    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var audioFile: AVAudioFile?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh_CN"))

    func start(audioURL: URL, onFinalText: @escaping (String) -> Void) {
        guard !isRecording else { return }
        Task {
            let allowed = await requestPermissions()
            guard allowed else {
                status = "Microphone or speech permission was denied"
                return
            }
            do {
                try beginRecognition(audioURL: audioURL, onFinalText: onFinalText)
            } catch {
                status = error.localizedDescription
                stop()
            }
        }
    }

    func stop(commitPartialText: ((String) -> Void)? = nil) {
        guard isRecording || task != nil else { return }
        let textToCommit = partialText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !textToCommit.isEmpty {
            commitPartialText?(textToCommit)
        }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        audioFile = nil
        isRecording = false
        partialText = ""
        level = 0
        status = "Saved"
    }

    private func beginRecognition(audioURL: URL, onFinalText: @escaping (String) -> Void) throws {
        task?.cancel()
        task = nil

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if #available(macOS 13.0, *) {
            request.addsPunctuation = true
        }
        self.request = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        audioFile = try AVAudioFile(forWriting: audioURL, settings: format.settings)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            try? self?.audioFile?.write(from: buffer)
            Task { @MainActor in
                self?.level = Self.rms(buffer: buffer)
            }
        }

        audioEngine.prepare()
        try audioEngine.start()

        isRecording = true
        status = "Listening"

        task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    self.partialText = text
                    if result.isFinal {
                        onFinalText(text)
                        self.partialText = ""
                    }
                }
                if let error {
                    self.status = error.localizedDescription
                    self.stop()
                }
            }
        }
    }

    private func requestPermissions() async -> Bool {
        let speechAllowed = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }

        let micAllowed = await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                continuation.resume(returning: allowed)
            }
        }

        return speechAllowed && micAllowed
    }

    private static func rms(buffer: AVAudioPCMBuffer) -> Float {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }
        var sum: Float = 0
        for frame in 0..<frameCount {
            sum += channel[frame] * channel[frame]
        }
        return min(1, sqrt(sum / Float(frameCount)) * 14)
    }
}
