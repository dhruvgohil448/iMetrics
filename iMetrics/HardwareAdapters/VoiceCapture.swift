#if DEBUG
import AVFoundation
import Combine

// Fixed four-second mono buffer. A tap can outlive cancellation, so it only owns this buffer.
final class VoiceSamples: @unchecked Sendable {
    private let lock = NSLock()
    private let buffer: AVAudioPCMBuffer

    init?(rate: Double) {
        guard rate.isFinite, (8000...192000).contains(rate),
              let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let samples = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate * 4)) else { return nil }
        buffer = samples
    }

    func append(_ input: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        guard input.format.sampleRate == buffer.format.sampleRate,
              let source = input.floatChannelData?[0], let target = buffer.floatChannelData?[0] else { return }
        let count = min(input.frameLength, buffer.frameCapacity - buffer.frameLength)
        guard count > 0 else { return }
        target.advanced(by: Int(buffer.frameLength)).update(from: source, count: Int(count))
        buffer.frameLength += count
    }

    // Provisional retry rule. Compare speech with the first half-second of room noise.
    func review() -> AVAudioPCMBuffer? {
        lock.lock()
        defer { lock.unlock() }
        guard buffer.frameLength == buffer.frameCapacity, let samples = buffer.floatChannelData?[0] else { return nil }
        let size = Int(buffer.frameLength) / 8
        func rms(_ window: Int) -> Double {
            var sum = 0.0
            for i in window * size..<(window + 1) * size {
                let v = Double(samples[i])
                sum += v * v
            }
            return sqrt(sum / Double(size))
        }
        let levels = (0..<8).map(rms)
        guard levels.allSatisfy(\.isFinite), levels.dropFirst(2).filter({ $0 > max(0.001, levels[0] * 2) }).count >= 2 else { return nil }
        return buffer
    }
}

@MainActor
final class VoiceCapture: ObservableObject {
    enum Phase { case idle, permission, quiet, speak, ready, playing, review }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var note: String?
    private let session = AVAudioSession.sharedInstance()
    private var engine: AVAudioEngine?
    private var clip: AVAudioPCMBuffer?
    private var timer: Task<Void, Never>?
    private var tapped = false
    private var token = UUID()
    private var active = false
    private var previous: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?

    nonisolated static func validRoute(inputs: [AVAudioSession.Port], outputs: [AVAudioSession.Port]) -> Bool {
        inputs == [.builtInMic] && outputs == [.builtInSpeaker]
    }

    private var builtIn: Bool {
        let route = session.currentRoute
        return Self.validRoute(inputs: route.inputs.map(\.portType), outputs: route.outputs.map(\.portType))
    }

    func start() {
        guard !PilotModel.device.simulator, phase == .idle else { return }
        note = nil
        switch AVAudioApplication.shared.recordPermission {
        case .undetermined:
            phase = .permission
            let id = token
            AVAudioApplication.requestRecordPermission { [weak self] allowed in
                Task { @MainActor in
                    guard let self, self.token == id else { return }
                    self.stop(allowed ? "Permission granted. Tap Record when ready." : "Microphone access declined. You can skip this check.")
                }
            }
            return
        case .granted: break
        default: stop("Microphone access is off. Review it in Settings or skip."); return
        }
        do {
            previous = (session.category, session.mode, session.categoryOptions)
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            active = true
            guard builtIn else { stop("Disconnect accessories and retry with the built-in microphone and speaker."); return }
            let engine = AVAudioEngine()
            self.engine = engine
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.channelCount > 0, format.commonFormat == .pcmFormatFloat32, !format.isInterleaved,
                  let samples = VoiceSamples(rate: format.sampleRate) else { stop("No usable microphone input."); return }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in samples.append(buffer) }
            tapped = true
            try engine.start()
            phase = .quiet
            timer = Task { [weak self] in
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                self?.phase = .speak
                try? await Task.sleep(for: .milliseconds(3300))
                guard !Task.isCancelled else { return }
                self?.finish(samples)
            }
        } catch { stop("Recording couldn’t start. Close other audio apps and retry.") }
    }

    private func finish(_ samples: VoiceSamples) {
        guard builtIn, phase == .speak else { stop("Audio route changed. Retry."); return }
        releaseAudio()
        guard let buffer = samples.review() else { stop("No clear change from room noise. Retry in a quiet place."); return }
        clip = buffer
        phase = .ready
    }

    func play() {
        guard let clip, phase == .ready || phase == .review else { return }
        do {
            previous = (session.category, session.mode, session.categoryOptions)
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            active = true
            guard speakerOnly else { stop("Select the built-in speaker and retry."); return }
            let engine = AVAudioEngine()
            self.engine = engine
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: clip.format)
            player.volume = 0.35
            try engine.start()
            phase = .playing
            let id = token
            player.scheduleBuffer(clip, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.token == id, self.phase == .playing else { return }
                    guard self.speakerOnly else { self.stop("Audio route changed. Retry."); return }
                    self.timer?.cancel()
                    self.releaseAudio()
                    self.phase = .review
                }
            }
            player.play()
            timer = Task { [weak self] in
                try? await Task.sleep(for: .seconds(8))
                if !Task.isCancelled { self?.stop("Playback timed out. Retry.") }
            }
        } catch { stop("Playback unavailable. Retry with the built-in speaker.") }
    }

    private var speakerOnly: Bool {
        session.currentRoute.outputs.map(\.portType) == [.builtInSpeaker]
    }

    func routeChanged() {
        if (phase == .playing && !speakerOnly) || ((phase == .quiet || phase == .speak) && !builtIn) {
            stop("Audio route changed. Retry with the built-in microphone and speaker.")
        }
    }

    private func releaseAudio() {
        if tapped { engine?.inputNode.removeTap(onBus: 0); tapped = false }
        engine?.stop()
        engine = nil
        if active { try? session.setActive(false, options: .notifyOthersOnDeactivation); active = false }
        if let previous { try? session.setCategory(previous.0, mode: previous.1, options: previous.2) }
        previous = nil
    }

    func stop(_ message: String? = nil) {
        token = UUID()
        timer?.cancel()
        releaseAudio()
        clip = nil
        phase = .idle
        note = message
    }
}
#endif
