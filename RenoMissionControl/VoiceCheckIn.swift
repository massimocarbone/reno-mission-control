#if os(iOS)
import AVFoundation
import Combine
@preconcurrency import Speech

// Serialize session transitions off the main thread, including rapid stop/start requests.
private enum AudioSessionActivation {
    private static let queue = DispatchQueue(label: "VoiceCheckIn.audioSession")

    static func activate() async throws {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
                    try session.setActive(true)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    static func deactivate() {
        queue.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

enum VoiceQuestion: String, CaseIterable {
    case mood = "Mood"
    case energy = "Energy"
    case mentalClarity = "Mental clarity"
    case anxiety = "Anxiety"
}

enum SpokenRating {
    static let numberWords = [
        "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"
    ]

    static func parse(_ transcript: String, for question: VoiceQuestion) -> Int? {
        let text = transcript.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "[.,!?]+$", with: "", options: .regularExpression)
        let prefix = "^(?:my )?\(question.rawValue.lowercased())\\s*(?:is\\s+|:\\s*|\\s+)"
        let number = text
            .replacingOccurrences(of: prefix, with: "", options: .regularExpression)
            .replacingOccurrences(of: "^(?:i'd say |i would say |it's |about |a )+", with: "",
                                  options: .regularExpression)
            .replacingOccurrences(of: "(?:\\s*/\\s*10| out of (?:ten|10))$", with: "",
                                  options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)

        if let value = Int(number), String(value) == number, (0...10).contains(value) {
            return value
        }
        return numberWords.firstIndex(of: number)
    }
    static func parseAll(_ transcript: String) -> [VoiceQuestion: Int]? {
        let text = transcript.lowercased()
            .replacingOccurrences(of: "’", with: "'")
        let scoreWords = numberWords.joined(separator: "|")
        let scorePattern = "(?:\\d{1,2}|\(scoreWords))"
        var ratings: [VoiceQuestion: Int] = [:]

        for question in VoiceQuestion.allCases {
            let label = question == .mentalClarity
                ? "(?:mental\\s+clarity|clarity)"
                : NSRegularExpression.escapedPattern(for: question.rawValue.lowercased())
            let pattern = "\\b(?:my\\s+)?\(label)\\b\\s*(?:(?:is|at|about|equals?)\\s*)?(?:a\\s+)?(\(scorePattern))\\b"
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  regex.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text)) == 1,
                  let scoreRange = Range(match.range(at: 1), in: text) else {
                return nil
            }

            let token = String(text[scoreRange])
            let score = Int(token) ?? numberWords.firstIndex(of: token)
            guard let score, (0...10).contains(score) else { return nil }
            ratings[question] = score
        }

        return ratings.count == VoiceQuestion.allCases.count ? ratings : nil
    }
}

@MainActor
final class VoiceCheckIn: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var isRunning = false
    @Published private(set) var status: String?

    private let synthesizer = AVSpeechSynthesizer()
    private let engine = AVAudioEngine()
    private let audioSession = AVAudioSession.sharedInstance()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    private var sessionID: UUID?
    private var utteranceID: ObjectIdentifier?
    private var captureID: UUID?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognition: SFSpeechRecognitionTask?
    private var deadline: Task<Void, Never>?
    private var settle: Task<Void, Never>?
    private var hasTap = false
    private var audioActive = false

    private var onRating: ((VoiceQuestion, Int) -> Void)?
    private var isRetry = false
    private var transcript = ""

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func start(onRating: @escaping (VoiceQuestion, Int) -> Void) async {
        guard !isRunning else { return }
        let id = UUID()
        sessionID = id
        self.onRating = onRating
        isRetry = false
        isRunning = true
        status = "Preparing voice check-in…"

        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { @Sendable in continuation.resume(returning: $0) }
        }
        guard sessionID == id else { return }
        guard speech == .authorized else {
            stop("Allow Speech Recognition in iPhone Settings, or use the manual ratings.")
            return
        }
        let microphone = await microphonePermission()
        guard sessionID == id else { return }
        guard microphone else {
            stop("Allow microphone access in iPhone Settings, or use the manual ratings.")
            return
        }
        guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            stop("On-device English speech recognition is unavailable. Use the manual ratings.")
            return
        }

        do {
            audioActive = true
            try await AudioSessionActivation.activate()
            guard sessionID == id else { return }
            askQuestion()
        } catch {
            guard sessionID == id else { return }
            stop("Couldn’t start audio. Try voice again or use the manual ratings.")
        }
    }

    func stop(_ message: String? = nil) {
        status = message
        guard isRunning else { return }
        sessionID = nil
        utteranceID = nil
        endCapture()
        synthesizer.stopSpeaking(at: .immediate)
        if audioActive {
            AudioSessionActivation.deactivate()
            audioActive = false
        }
        onRating = nil
        isRunning = false
    }

    func handleInterruption(_ notification: Notification) {
        guard audioActive,
              let rawValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: rawValue) == .began else { return }
        stop("Audio was interrupted. Try voice again or finish with the manual ratings.")
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            guard let self, self.utteranceID == id else { return }
            self.utteranceID = nil
            self.listen()
        }
    }

    private func askQuestion() {
        status = isRetry ? "Four ratings · try again" : "Four ratings"
        let prompt = isRetry
            ? "I didn't catch all four. Say the labeled scores again: mood, energy, mental clarity, anxiety. Use zero to ten."
            : "Quick check-in. Say each measurement with its score, from zero to ten: mood, energy, mental clarity, anxiety."
        let utterance = AVSpeechUtterance(string: prompt)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utteranceID = ObjectIdentifier(utterance)
        synthesizer.speak(utterance)
    }

    private func listen() {
        guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            stop("Speech recognition became unavailable. Use the manual ratings.")
            return
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            stop("No microphone input is available. Use the manual ratings.")
            return
        }

        let id = UUID()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = SpokenRating.numberWords + ["mood", "energy", "mental clarity", "clarity", "anxiety"]
        self.request = request
        captureID = id
        transcript = ""

        input.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in
            request.append(buffer)
        }
        hasTap = true

        do {
            engine.prepare()
            try engine.start()
        } catch {
            stop("Couldn’t use the microphone. Try voice again or use the manual ratings.")
            return
        }
        status = "Listening for four ratings…"
        recognition = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinished = result?.isFinal == true || error != nil
            Task { @MainActor [weak self] in
                self?.received(text, finished: isFinished, for: id)
            }
        }
        deadline = evaluation(after: 20_000_000_000, for: id)
    }

    private func received(_ text: String?, finished: Bool, for id: UUID) {
        guard captureID == id else { return }
        if let text, text != transcript {
            transcript = text
            settle?.cancel()
            if SpokenRating.parseAll(text) != nil {
                settle = evaluation(after: 1_200_000_000, for: id)
            }
        }
        if finished {
            evaluateCapture(for: id)
        }
    }

    private func evaluation(after delay: UInt64, for id: UUID) -> Task<Void, Never> {
        Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: delay)
                self?.evaluateCapture(for: id)
            } catch {
                // Capture ended or the transcript changed.
            }
        }
    }

    private func evaluateCapture(for id: UUID) {
        guard captureID == id else { return }
        let scores = SpokenRating.parseAll(transcript)
        endCapture()

        guard let scores else {
            if isRetry {
                stop("I couldn’t hear all four clear scores. You can finish using the manual ratings.")
            } else {
                isRetry = true
                askQuestion()
            }
            return
        }

        for question in VoiceQuestion.allCases {
            if let score = scores[question] {
                onRating?(question, score)
            }
        }
        isRetry = false
        stop("Voice check-in complete. Review your ratings and save.")
    }

    private func endCapture() {
        captureID = nil
        deadline?.cancel()
        settle?.cancel()
        deadline = nil
        settle = nil
        if hasTap {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            hasTap = false
        }
        request?.endAudio()
        request = nil
        recognition?.cancel()
        recognition = nil
    }

    private func microphonePermission() async -> Bool {
        if #available(iOS 17.0, *) {
            return await AVAudioApplication.requestRecordPermission()
        } else {
            return await legacyMicrophonePermission()
        }
    }

    @available(iOS, deprecated: 17.0)
    private func legacyMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            audioSession.requestRecordPermission { continuation.resume(returning: $0) }
        }
    }
}
#endif
