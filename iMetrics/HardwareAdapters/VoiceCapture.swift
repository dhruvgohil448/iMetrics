#if DEBUG
import AVFoundation
import Combine

struct VoiceMeasurement {
    let sampleRate: Double
    let activeMilliseconds: Int
    let longestMilliseconds: Int
}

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

    // Read only completed 100 ms intervals. Copy under the lock, then analyse
    // off the tap thread so UI work never runs in the audio callback.
    func meterLevels(after completed: Int) -> [Double] {
        lock.lock()
        let capacity = Int(buffer.frameCapacity)
        let end = Int(buffer.frameLength) * 40 / capacity
        guard completed >= 0, completed < end, let source = buffer.floatChannelData?[0] else {
            lock.unlock()
            return []
        }
        let start = completed * capacity / 40
        let data = Array(UnsafeBufferPointer(start: source + start, count: end * capacity / 40 - start))
        lock.unlock()
        return (completed..<end).map { index in
            let lower = index * capacity / 40 - start
            let upper = (index + 1) * capacity / 40 - start
            let window = data[lower..<upper]
            var sum = 0.0
            var squares = 0.0
            for sample in window {
                let v = Double(sample)
                guard v.isFinite else { return 0 }
                sum += v
                squares += v * v
            }
            let count = Double(window.count)
            let mean = sum / count
            let power = squares / count - mean * mean
            // Relative digital level, from -60 dBFS to full scale.
            return power > 0.000001 ? min(1, 1 + log10(power) / 6) : 0
        }
    }

    // Provisional playback eligibility only. Signal energy cannot establish intelligibility.
    func review() -> (buffer: AVAudioPCMBuffer, measurement: VoiceMeasurement)? {
        lock.lock()
        defer { lock.unlock() }
        guard buffer.frameLength == buffer.frameCapacity, let samples = buffer.floatChannelData?[0] else { return nil }
        // Divide all four seconds into 40 ms windows, including fractional frame boundaries.
        let frames = Int(buffer.frameLength)
        var levels = [Double]()
        levels.reserveCapacity(100)
        for window in 0..<100 {
            let range = (window * frames / 100)..<((window + 1) * frames / 100)
            var sum = 0.0
            var squares = 0.0
            var saturated = 0
            for i in range {
                let value = Double(samples[i])
                guard value.isFinite, abs(value) <= 1 else { return nil }
                if abs(value) >= 0.999 { saturated += 1 }
                sum += value
                squares += value * value
            }
            guard saturated * 100 < range.count else { return nil }
            let mean = sum / Double(range.count)
            // Remove DC before comparing energy with the quiet first second.
            levels.append(sqrt(max(0, squares / Double(range.count) - mean * mean)))
        }
        let noise = levels.prefix(25).sorted()[18]
        let threshold = max(0.001, noise * 2)
        var activeWindows = 0
        var consecutive = 0
        var longest = 0
        for level in levels.dropFirst(25) {
            if level > threshold {
                activeWindows += 1
                consecutive += 1
                longest = max(longest, consecutive)
            } else {
                consecutive = 0
            }
        }
        guard activeWindows >= 10, longest >= 3 else { return nil }
        return (buffer, VoiceMeasurement(sampleRate: buffer.format.sampleRate,
                                         activeMilliseconds: activeWindows * 40,
                                         longestMilliseconds: longest * 40))
    }
}

@MainActor
final class VoiceCapture: ObservableObject {
    enum Phase { case idle, permission, quiet, speak, ready, playing, review }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var levels: [Double] = []
    @Published private(set) var playbackProgress = 0.0
    @Published private(set) var note: String?
    private let session = AVAudioSession.sharedInstance()
    private var engine: AVAudioEngine?
    private(set) var measurement: VoiceMeasurement?

    // Only the playback completion callback can enter review. A replay or cancellation
    // removes eligibility until playback completes again.
    var reviewedID: String? {
        guard phase == .review, clip != nil else { return nil }
        return measurement == nil ? Guide.speaker.id : Guide.voice.id
    }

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
                let deadline = ContinuousClock.now + .milliseconds(4300)
                while !Task.isCancelled {
                    guard let self else { return }
                    let batch = samples.meterLevels(after: levels.count)
                    if !batch.isEmpty { levels.append(contentsOf: batch) }
                    if levels.count >= 10 && phase == .quiet { phase = .speak }
                    if levels.count == 40 { finish(samples); return }
                    if ContinuousClock.now >= deadline {
                        stop("Recording incomplete. Please retry.")
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
        } catch { stop("Recording couldn’t start. Close other audio apps and retry.") }
    }

    private func finish(_ samples: VoiceSamples) {
        guard builtIn, phase == .speak else { stop("Audio route changed. Retry."); return }
        releaseAudio()
        guard let review = samples.review() else { stop("Recording unclear or incomplete. Retry in a quiet place and speak at a normal volume."); return }
        clip = review.buffer
        measurement = review.measurement
        phase = .ready
    }

    // Three identical 500 Hz pulses with short fades. Digital amplitude is not measured loudness.
    nonisolated static func speakerPattern() -> AVAudioPCMBuffer? {
        let rate = 48000
        let count = rate * 3 / 2
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for index in 0..<count {
            let offset = index % (rate / 2)
            let edge = min(offset, rate / 4 - offset)
            let gain = min(1, max(0, Double(edge) / 480))
            channel[index] = Float(0.2 * gain * sin(2 * Double.pi * 500 * Double(offset) / Double(rate)))
        }
        return buffer
    }

    func startSpeaker() {
        guard !PilotModel.device.simulator, phase == .idle else { return }
        guard let pattern = Self.speakerPattern() else { note = "Audio unavailable. Try again."; return }
        note = nil
        clip = pattern
        phase = .ready
        play()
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
            playbackProgress = 0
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
                let deadline = ContinuousClock.now + .seconds(8)
                while !Task.isCancelled {
                    guard let self, token == id, phase == .playing else { return }
                    if ContinuousClock.now >= deadline { stop("Playback timed out. Retry."); return }
                    if let render = player.lastRenderTime, let time = player.playerTime(forNodeTime: render),
                       time.isSampleTimeValid, time.sampleTime >= 0 {
                        playbackProgress = min(1, Double(time.sampleTime) / Double(clip.frameLength))
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                }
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
        levels = []
        playbackProgress = 0
        measurement = nil
        phase = .idle
        note = message
    }
}
#endif
