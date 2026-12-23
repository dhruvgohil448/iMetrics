#if DEBUG
import AVFoundation
import SwiftUI

struct VoiceCheck: View {
    @ObservedObject var model: PilotModel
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
                            InstrumentHero(art: .consent, eyebrow: "Built-in microphone", title: "Record four seconds",
                                           detail: "With permission, disconnect accessories and find a quiet place. Stay silent for a second, then say “one, two, three”. Avoid private speech.")
                            Text("Your voice stays in memory for playback. Leaving deletes it. Only your answer is saved.")
                            if let note = audio.note { Text(note).font(.headline) }
                            Button("Record") { if eligible { audio.start() } }.buttonStyle(.borderedProminent)
                            Button("Skip for now") { record("Skip for now") }
                        case .permission:
                            Text("Waiting for microphone permission")
                        case .quiet, .speak:
                            Label("Recording", systemImage: "record.circle.fill").foregroundStyle(.red)
                            Text(audio.phase == .quiet ? "Stay quiet" : "Say one, two, three").font(.largeTitle.bold())
                            Button("Stop recording") { audio.stop("Recording discarded.") }
                        case .playing:
                            Label("Playing on built-in speaker", systemImage: "speaker.wave.2")
                            Button("Stop playback") { audio.stop() }
                        case .ready, .review:
                            Text("Listen to your recording").font(.title.bold())
                            Text("Set a comfortable volume. Listen for missing words, crackling or distortion.")
                            Button("Play recording") { if eligible { audio.play() } }.buttonStyle(.borderedProminent)
                            if audio.phase == .review {
                                ForEach(Guide.voice.answers, id: \.label) { answer in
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
        guard eligible, model.saveObservation("AU-04", answer: answer) else { return }
        audio.stop()
        dismiss()
    }
}
#endif
