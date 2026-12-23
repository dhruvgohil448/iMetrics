#if DEBUG
import SwiftUI

struct ProfileRows: View {
    let profile: ModelProfile

    var body: some View {
        LabeledContent("Storage options", value: profile.capacities.map(Registry.storageLabel).joined(separator: ", "))
        LabeledContent("Connector", value: profile.port.rawValue)
        LabeledContent("Biometrics", value: profile.biometry)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Expected biometrics")
            .accessibilityValue(profile.biometry)
            .accessibilityIdentifier("profile-biometry")
        LabeledContent("Controls", value: profile.controlSummary)
        LabeledContent("Rear cameras", value: profile.cameraSummary)
        if profile.dualDisplay { LabeledContent("Screens", value: "Inner and outer") }
        LabeledContent("Display", value: "Up to \(profile.refreshHz) Hz")
        if let url = profile.specification {
            Link(destination: url) {
                Label("Apple technical specifications", systemImage: "arrow.up.right.square")
            }
        }
    }
}

struct DeviceProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var reference: String?
    private var detected: ModelProfile? { Registry.profile(for: PilotModel.device.model) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    InstrumentHero(art: .phone, eyebrow: "iOS " + UIDevice.current.systemVersion,
                                   title: detected?.name ?? (PilotModel.device.simulator ? "Simulator" : "Unknown model"),
                                   detail: "Confirm the model name and capacity in Settings → General → About.")
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                Section {
                    Picker("Compare model", selection: $reference) {
                        Text(detected?.name ?? "Choose a model").tag(nil as String?)
                        ForEach(Registry.profiles.filter { $0.id != detected?.id }) { item in
                            Text(item.name).tag(Optional(item.name))
                        }
                    }
                    if let profile = Registry.named(reference) ?? detected {
                        ProfileRows(profile: profile)
                    }
                } header: {
                    Text("Reference specifications")
                } footer: {
                    Text("These are expected features only. Comparing a model does not change your inspection, verify the hardware or determine regional SIM support.")
                }
                Section {
                    Link("Identify your iPhone model", destination: URL(string: "https://support.apple.com/en-us/108044")!)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Device profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
#endif
