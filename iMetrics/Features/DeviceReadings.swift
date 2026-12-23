#if DEBUG
import SwiftUI

struct DeviceReadings: View {
    @ObservedObject var model: PilotModel
    @Environment(\.scenePhase) private var phase
    @State private var sample: PowerSnapshot?

    var body: some View {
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
                }.frame(minHeight: 44)
            }
        }.panel()
    }
}
#endif
