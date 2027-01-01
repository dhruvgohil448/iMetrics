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
    private enum Check: Hashable { case taps, cable, pad }
    @State private var active: Check?
    @State private var review: Check?
    @State private var message = ""
    @State private var messageFor: Check?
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
                let progress = model.session.map(InstrumentProgress.init)
                let basic: [Check] = progress?.suggestCharging == true ? [.cable, .taps] : [.taps, .cable]
                let order: [Check] = progress?.suggestWireless == true ? [.pad] + basic :
                    basic + (progress?.wireless == true ? [.pad] : [])
                ForEach(order, id: \.self) { item in
                    switch item {
                    case .taps: check(.taps, "Haptics", "waveform", Guide.haptics, "Play two taps")
                    case .pad: check(.pad, "Wireless charging", "bolt.circle", Guide.wireless, "Watch for wireless charging")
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
                case .cable, .pad:
                    let result = try await PowerSnapshot.watchCharging(
                        continueWatching: { ready && active == check },
                        countdown: { remaining = $0 }
                    )
                    guard ready, active == check, !Task.isCancelled else { return }
                    switch result {
                    case .connected:
                        sample = PowerSnapshot.read()
                    case .needsUnplugging:
                        message = "Disconnect the cable and lift the phone off the pad before starting."
                    case .unknown:
                        message = "iOS couldn’t report the power state. Try again later."
                    case .inconclusive:
                        message = "No change detected. Check the power source and charge limit, then retry."
                    }
                    if result != .connected {
                        messageFor = check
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
        messageFor = nil
    }

    private func check(_ kind: Check, _ title: String, _ icon: String, _ guide: Guide, _ action: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon).font(.headline)
            if kind == .taps && !PowerSnapshot.canRequestHaptics {
                Text("Haptics unavailable on this device.")
            } else if kind == .cable && model.session?.plan.missing[guide.id] != nil {
                Text("Select a cable and charger in the inspection setup to include this check.")
            } else if active == kind {
                if kind == .taps {
                    Text("Feel for two taps…")
                } else {
                    Text(kind == .pad ? "Place the phone on the pad now" : "Connect the cable now")
                    ProgressView(value: Double(30 - remaining), total: 30) {
                        Text("\(remaining)s remaining").monospacedDigit()
                    }
                }
                Button("Cancel") { reset() }.frame(minHeight: 44)
            } else if review == kind {
                if kind == .pad {
                    Text("iOS reported charging or full. Was the phone on the pad with no cable connected?")
                    Text("iOS doesn’t identify the pad type or wattage.").font(.footnote)
                } else {
                    Text(kind == .taps ? "What did you feel?" : "iOS reported charging or full. Did you connect the cable?")
                }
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
                if kind != .taps {
                    Text("Start unplugged. You’ll have 30 seconds to connect.")
                    if messageFor == kind { Text(message).foregroundStyle(Theme.muted) }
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
