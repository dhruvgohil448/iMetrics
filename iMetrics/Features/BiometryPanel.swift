#if DEBUG
import SwiftUI

struct BiometryPanel: View {
    @ObservedObject var model: PilotModel
    @StateObject private var reader = BiometryReader()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    InstrumentHero(art: .shield, eyebrow: "Owner only", title: reader.method,
                                   detail: "Hand the iPhone to its owner. Only they should start the system prompt. No passcode is accepted here.")
                    VStack(alignment: .leading, spacing: 14) {
                        Text(reader.state.message).font(.headline)
                        if reader.state == .ready {
                            Text("By continuing, you agree to use your enrolled biometric for this check.")
                            Button("I agree, authenticate") { run(reader.authenticate) }
                                .buttonStyle(.borderedProminent).controlSize(.large)
                        } else if reader.state == .evaluating {
                            Button("Cancel authentication", action: reader.cancel).frame(minHeight: 44)
                        } else if reader.state != .simulator {
                            Button("Check availability") { run(reader.check) }
                                .buttonStyle(.borderedProminent).controlSize(.large)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).panel()
                    Text("iOS handles authentication. This preview stores no biometric data and leaves the report unchanged. Authentication cannot verify ownership, original parts or enrollment after reset.")
                        .foregroundStyle(Theme.muted)
                }.pilotSheetContent()
            }
            .background(Theme.background)
            .navigationTitle("Biometric check").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { reader.cancel(); dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Stop for safety", role: .destructive) {
                        reader.cancel()
                        model.stopBeforeCapture()
                        dismiss()
                    }.accessibilityIdentifier("biometry-safety-stop")
                }
            }
        }
        .onDisappear { reader.cancel() }
        .onChange(of: phase) { _, next in
            // The system authentication sheet can temporarily make the scene inactive.
            if next == .background { reader.cancel(); dismiss() }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot { stopForHeat() }
        }
    }

    private func run(_ action: () -> Void) {
        guard phase == .active, model.sameEnvironment, !model.needsConsent,
              !model.busy, !model.running, model.session?.stopped == false else { return }
        if model.hot { stopForHeat() } else { action() }
    }

    private func stopForHeat() {
        reader.cancel()
        model.stopForThermalState()
        dismiss()
    }
}
#endif
