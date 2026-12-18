import AVFoundation
import Speech
import SwiftUI

/// Hands-free cooking: listens on this iPhone for "next", "back", "read it" and "timer", and can read a step aloud.
/// Speech is recognized on the device only; nothing is recorded or sent anywhere.
@MainActor
final class HandsFree: ObservableObject {
    enum Command { case next, back, read, timer }

    @Published private(set) var isListening = false
    @Published private(set) var problem: String?
    var onCommand: ((Command) -> Void)?

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var handled = 0
    private let voice = AVSpeechSynthesizer()

    func start() async {
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard speech == .authorized, mic else {
            problem = String(localized: "Turn on Microphone and Speech Recognition for Zusammen in Settings to cook hands-free.")
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) /* the commands are English words, so listen in English */,
              recognizer.supportsOnDeviceRecognition else {
            problem = String(localized: "Hands-free needs speech recognition on this iPhone, which isn't available for your language yet.")
            return
        }
        self.recognizer = recognizer
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .mixWithOthers, .duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let input = engine.inputNode
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { [weak self] buffer, _ in
                self?.request?.append(buffer)
            }
            engine.prepare()
            try engine.start()
            isListening = true
            problem = nil
            listen()
        } catch {
            problem = String(localized: "The microphone couldn't start. Try again.")
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if engine.isRunning {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Recognition runs in short sessions; each one restarts when it ends.
    private func listen() {
        guard isListening, let recognizer else { return }
        task?.cancel()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.taskHint = .confirmation
        self.request = request
        handled = 0
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result { self.scan(result.bestTranscription.segments.map(\.substring)) }
                if error != nil || result?.isFinal == true {
                    if self.isListening { self.listen() }
                }
            }
        }
    }

    private func scan(_ words: [String]) {
        guard words.count > handled else { return }
        let fresh = words[handled...].map { $0.lowercased() }
        handled = words.count
        for word in fresh {
            switch word {
            case "next", "continue", "done": onCommand?(.next)
            case "back", "previous", "before": onCommand?(.back)
            case "read", "repeat", "again": onCommand?(.read)
            case "timer": onCommand?(.timer)
            default: continue
            }
        }
    }

    func read(_ text: String) {
        voice.stopSpeaking(at: .immediate)
        voice.speak(AVSpeechUtterance(string: text))
    }
}
