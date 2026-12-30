#if DEBUG
import AVFoundation
import SwiftUI

struct VoiceCheck: View {
    @ObservedObject var model: PilotModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var speakerOnly = false
    private var guide: Guide { speakerOnly ? .speaker : .voice }
    @StateObject private var audio = VoiceCapture()
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if PilotModel.device.simulator {
                        InstrumentRow(title: "Audio checks require a physical iPhone", symbol: "waveform",
                                      detail: "The microphone and speaker remain unverified.").panel()
                    } else {
                        switch audio.phase {
                        case .idle:
                            Picker("Audio check", selection: $speakerOnly) {
                                Text("Microphone").tag(false)
                                Text("Speaker").tag(true)
                            }.pickerStyle(.segmented)
                            if speakerOnly {
                                Label("Three short tones", systemImage: "speaker.wave.2").font(.title2.bold())
                                Text("Disconnect accessories and set a low volume. Hold the phone away from your ear. Listen for three clear tones. No microphone access is needed.")
                                Button("Play three tones") { if eligible { audio.startSpeaker() } }.buttonStyle(.borderedProminent)
                            } else {
                                InstrumentHero(art: .consent, eyebrow: "Built-in microphone", title: "Record four seconds",
                                               detail: "With permission, disconnect accessories and find a quiet place. Stay silent for a second, then say “one, two, three”. Avoid private speech.")
                                Text("Your voice stays in memory for playback. Leaving deletes it. Only your answer is saved.")
                                Button("Record") { if eligible { audio.start() } }.buttonStyle(.borderedProminent)
                            }
                            if let note = audio.note { Text(note).font(.headline) }
                            Button("Skip for now") { record("Skip for now") }
                        case .permission:
                            Text("Waiting for microphone permission")
                        case .quiet, .speak:
                            RecordingMeter(levels: audio.levels, reduceMotion: reduceMotion)
                            Button("Stop recording", role: .destructive) { audio.stop("Recording discarded.") }
                                .buttonStyle(.bordered)
                        case .playing:
                            Label("Playing on built-in speaker", systemImage: "speaker.wave.2")
                            ProgressView(value: audio.playbackProgress)
                                .accessibilityLabel("Playback progress")
                            Button("Stop playback") { audio.stop() }
                        case .ready, .review:
                            Text(speakerOnly ? "How did the tones sound?" : "Listen to your recording").font(.title.bold())
                            Text(speakerOnly ? "Check the volume and replay if unsure. Your observation cannot verify speaker health." : "Set a comfortable volume. Listen for missing words, crackling or distortion.")
                            if let measurement = audio.measurement {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Built-in microphone").font(.headline)
                                    LabeledContent("Sample rate", value: String(format: "%.0f Hz", measurement.sampleRate))
                                    LabeledContent("Above background", value: String(format: "%.2f s of 4 s", Double(measurement.activeMilliseconds) / 1000))
                                    Text("Other sounds can count too. Listen back to check that each word is clear.")
                                        .font(.footnote)
                                }.monospacedDigit().panel()
                            }
                            Button(speakerOnly ? "Replay tones" : "Play recording") { if eligible { audio.play() } }.buttonStyle(.borderedProminent)
                            if audio.phase == .review {
                                ForEach(guide.answers, id: \.label) { answer in
                                    Button(answer.label) { record(answer.label) }
                                }
                            }
                            Button("Discard and retry") { audio.stop() }
                        }
                    }
                }.controlSize(.large).pilotSheetContent()
            }
            .background(Theme.background)
            .navigationTitle("Mic & speaker").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { audio.stop(); dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Stop for safety") { audio.stop(); model.stopBeforeCapture(); dismiss() }
                }
            }
        }
        .onAppear {
            if let session = model.session {
                speakerOnly = InstrumentProgress(session).suggestSpeaker
            }
        }
        .onDisappear { audio.stop() }
        .onChange(of: scene) { _, phase in
            if phase == .background || (phase != .active && audio.phase != .permission) { audio.stop("Interrupted. Retry when ready.") }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification).receive(on: DispatchQueue.main)) { _ in audio.routeChanged() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification).receive(on: DispatchQueue.main)) { _ in audio.stop("Audio interrupted. Retry.") }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot { thermalStop() }
        }
    }

    private var eligible: Bool {
        guard !model.hot else { thermalStop(); return false }
        return scene == .active && !model.busy && !model.running && model.sameEnvironment &&
            !model.needsConsent && model.session?.stopped == false
    }

    private func thermalStop() {
        audio.stop()
        model.stopForThermalState()
        dismiss()
    }

    private func record(_ answer: String) {
        guard eligible, model.saveObservation(guide.id, answer: answer, audio: audio) else { return }
        audio.stop()
        dismiss()
    }
}
struct RecordingMeter: View {
    let levels: [Double]
    let reduceMotion: Bool

    var body: some View {
        let quiet = levels.count < 10
        let elapsed = Double(levels.count) / 10
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label {
                    Text("Recording")
                } icon: {
                    Image(systemName: "record.circle.fill").foregroundStyle(.red)
                }
                Spacer()
                Text(String(format: "%.1f / 4 s", elapsed)).monospacedDigit()
            }.font(.subheadline.bold())
            Text(quiet ? "Stay quiet" : "Say “one, two, three”")
                .font(.system(.title, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text(quiet ? "Measuring background noise." : "Speak at your normal volume.")
                .fixedSize(horizontal: false, vertical: true)
            GeometryReader { proxy in
                let step = proxy.size.width / 40
                HStack(spacing: 0) {
                    ForEach(0..<40, id: \.self) { index in
                        let recorded = index < levels.count
                        let level = recorded ? levels[index] : 0
                        Capsule()
                            .fill(Theme.solid.opacity(recorded ? 1 : 0.18))
                            .frame(width: step * 0.62, height: 4 + CGFloat(level) * 76)
                            .frame(width: step, height: 80)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: levels.count)
            }
            .frame(height: 80)
            .accessibilityHidden(true)
            GeometryReader { proxy in
                Capsule().fill(Theme.solid.opacity(0.15))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Theme.solid).frame(width: proxy.size.width * CGFloat(elapsed / 4))
                    }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
            Text(quiet ? "Step 1 of 2 · Room noise" : "Step 2 of 2 · Your voice")
                .font(.footnote.weight(.semibold))
        }
        .foregroundStyle(Theme.ink)
        .padding(20)
        .background(quiet ? Theme.peach : Theme.mint, in: RoundedRectangle(cornerRadius: Theme.radius))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: quiet)
    }
}
#endif
