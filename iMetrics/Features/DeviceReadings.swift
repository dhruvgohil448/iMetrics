#if DEBUG
import SwiftUI

struct DeviceReadings: View {
    @ObservedObject var model: PilotModel
    @Environment(\.scenePhase) private var phase
    @State private var sample: PowerSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            readings
            checks
        }
    }

    private var readings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Device readings", systemImage: "battery.75percent").font(.headline)
            if let sample {
                LabeledContent("Charge", value: sample.charge.map { "\($0)%" } ?? "Unknown")
                LabeledContent("Power", value: sample.state)
                LabeledContent("Thermal state", value: sample.thermal)
                LabeledContent("Haptic support", value: sample.supportsHaptics ? "Available" : "Unavailable")
                Text("Read at \(sample.date.formatted(date: .omitted, time: .standard)). Battery health and haptic function remain unverified.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            if PilotModel.device.simulator {
                Text("Battery, thermal and haptic readings require an iPhone.").foregroundStyle(Theme.muted)
            } else {
                Button(sample == nil ? "Read device status" : "Refresh readings") {
                    guard phase == .active, !model.running, !model.busy, model.sameEnvironment,
                          !model.needsConsent, model.session?.stopped == false else { return }
                    guard !model.hot else { model.stopForThermalState(); return }
                    sample = PowerSnapshot.read()
                }.frame(minHeight: 44).disabled(active != nil || review != nil || !ready)
            }
        }.panel()
    }
    private enum Check: Hashable { case taps, cable }
    @State private var active: Check?
    @State private var review: Check?
    @State private var message = ""
    @State private var remaining = 30
    @Environment(\.dismiss) private var dismiss

    private var ready: Bool {
        phase == .active && !PilotModel.device.simulator && !model.running && !model.busy &&
        model.sameEnvironment && !model.needsConsent && model.session?.stopped == false && !model.hot
    }

    private var checks: some View {
        VStack(alignment: .leading, spacing: 16) {
            if PilotModel.device.simulator {
                Text("Haptics and charging checks require a physical iPhone.")
                    .foregroundStyle(Theme.muted).panel()
            } else {
                let chargingFirst = model.session.map { InstrumentProgress($0).suggestCharging } ?? false
                let order: [Check] = chargingFirst ? [.cable, .taps] : [.taps, .cable]
                ForEach(order, id: \.self) { item in
                    switch item {
                    case .taps: check(.taps, "Haptics", "waveform", Guide.haptics, "Play two taps")
                    case .cable: check(.cable, "Wired charging", "bolt.fill", Guide.wired, "Watch for charging")
                    }
                }
            }
        }
        .task(id: active) {
            guard let check = active, ready else { return }
            do {
                switch check {
                case .taps:
                    PowerSnapshot.requestTap()
                    try await Task.sleep(for: .milliseconds(450))
                    guard ready, active == check else { return }
                    PowerSnapshot.requestTap()
                    try await Task.sleep(for: .milliseconds(250))
                case .cable:
                    let result = try await PowerSnapshot.watchCharging(
                        continueWatching: { ready && active == check },
                        countdown: { remaining = $0 }
                    )
                    switch result {
                    case .connected:
                        sample = PowerSnapshot.read()
                    case .needsUnplugging:
                        message = "Start unplugged and off wireless power. If the state is unknown, retry later."
                        active = nil
                        return
                    case .inconclusive:
                        message = "Charging change unconfirmed. Check the cable, power source and charge limit. This alone cannot identify a fault."
                        active = nil
                        return
                    }
                }
                guard ready, active == check, !Task.isCancelled else { return }
                review = check
                active = nil
            } catch { return }
        }
        .onChange(of: ready) { _, allowed in
            if !allowed { reset() }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot {
                reset()
                model.stopForThermalState()
                dismiss()
            }
        }
    }

    private func reset() {
        active = nil
        review = nil
        message = ""
    }

    private func check(_ kind: Check, _ title: String, _ icon: String, _ guide: Guide, _ action: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon).font(.headline)
            if kind == .taps && !PowerSnapshot.canRequestHaptics {
                Text("Haptics unavailable on this device.")
            } else if kind == .cable && model.session?.plan.missing[guide.id] != nil {
                Text("Select a cable and charger in the inspection setup to include this check.")
            } else if active == kind {
                Text(kind == .taps ? "Feel for two taps…" : "Connect the cable now · \(remaining)s").monospacedDigit()
                Button("Cancel") { reset() }.frame(minHeight: 44)
            } else if review == kind {
                Text(kind == .taps ? "What did you feel?" : "iOS reported charging or full. Did you connect the cable?")
                Text("Your answer is saved as a buyer observation. Hardware remains unverified.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                ForEach(guide.answers, id: \.label) { choice in
                    Button(choice.label) {
                        guard ready, review == kind else { return }
                        if model.saveObservation(guide.id, answer: choice.label) {
                            reset()
                            dismiss()
                        }
                    }.frame(minHeight: 44)
                }
                Button("Discard and retry") { reset() }.frame(minHeight: 44)
            } else {
                Text(guide.instruction)
                if kind == .cable {
                    Text("Start unplugged. You’ll have 30 seconds to connect.")
                    if !message.isEmpty { Text(message).foregroundStyle(Theme.muted) }
                }
                Button(action) {
                    guard ready else { return }
                    reset()
                    remaining = 30
                    active = kind
                }.buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(!ready || active != nil || review != nil)
            }
        }.panel()
    }

}
#endif
