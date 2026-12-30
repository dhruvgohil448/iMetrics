#if DEBUG
import SwiftUI

struct MotionPanel: View {
    @ObservedObject var model: PilotModel
    @StateObject private var reader = MotionReader()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var kind = MotionKind.acceleration

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if model.session?.scope == .full {
                        Picker("Sensor", selection: $kind) {
                            ForEach(MotionKind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.segmented).disabled(reader.running)
                    }
                    InstrumentHero(art: .phone, eyebrow: kind.rawValue,
                                   title: reader.running ? reader.prompt : "Measure motion",
                                   detail: "Hold the phone still for two seconds. Then gently tilt and turn it for three seconds. Keep a secure grip.")
                    if !reader.available(kind) {
                        Label("Sensor unavailable on this device", systemImage: "exclamationmark.circle").panel()
                    } else {
                        if let trace = reader.trace, trace.kind == kind {
                            VStack(alignment: .leading, spacing: 12) {
                                LabeledContent("Samples", value: String(trace.count))
                                LabeledContent("Measured rate", value: String(format: "%.1f Hz", trace.rate))
                                LabeledContent("Peak change", value: String(format: "%.2f ", trace.peakChange) + (kind == .rotation ? "rad/s" : "g"))
                                if !reader.running {
                                    if trace.count > 0 {
                                        let unit = kind == .rotation ? "rad/s" : "g"
                                        Text("Peak change by axis (\(unit))").font(.subheadline.bold())
                                        Text(String(format: "X %.2f   Y %.2f   Z %.2f", trace.axisChange.x,
                                                    trace.axisChange.y, trace.axisChange.z))
                                        LabeledContent("Sustained motion", value: String(format: "%.2f s", trace.longestMovement))
                                    }
                                    Text(reader.prompt).font(.headline)
                                }
                            }.monospacedDigit().panel()
                        }
                        Button(reader.running ? "Cancel measurement" : "Start measurement") {
                            if reader.running { reader.stop(); return }
                            guard phase == .active, model.sameEnvironment, !model.needsConsent,
                                  model.session?.stopped == false, !model.busy, !model.running else { return }
                            if model.hot { thermalStop() } else { reader.start(kind) }
                        }.buttonStyle(.borderedProminent).controlSize(.large)
                    }
                    Text("Development only. Readings stay in memory while this sheet is open. They don’t affect your report.").foregroundStyle(Theme.muted)
                }.pilotSheetContent()
            }.background(Theme.background)
            .navigationTitle("Motion sensors").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { reader.stop(); dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Stop for safety", role: .destructive) { reader.stop(); model.stopBeforeCapture(); dismiss() }
                }
            }
        }
        .onDisappear { reader.stop() }
        .onChange(of: phase) { _, phase in if phase != .active { reader.stop() } }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot { thermalStop() }
        }
    }

    private func thermalStop() {
        reader.stop()
        model.stopForThermalState()
        dismiss()
    }
}
#endif
