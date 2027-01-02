#if DEBUG
import SwiftUI

struct DeviceDetails: Codable {
    static let models = Registry.profiles.map(\.name)
    static let capacities = Set(Registry.profiles.flatMap(\.capacities)).sorted()

    var accessories: Set<Accessory> {
        var items = Set<Accessory>()
        if charger { items.insert(.charger) }
        if wifi { items.insert(.wifi) }
        if bluetooth { items.insert(.bluetooth) }
        if nfcTag == true { items.insert(.nfc) }
        if wirelessPad { items.insert(.pad) }
        return items
    }

    func discrepancies(identifier: String) -> [String] {
        let detected = Registry.profile(for: identifier)
        var reasons: [String] = []
        if let detected, let settingsModel, detected.name != settingsModel {
            reasons.append("The device lookup suggests " + detected.name + ". Recheck the model shown in About.")
        }
        if let profile = Registry.named(settingsModel) ?? detected, let capacityGB,
           !profile.capacities.contains(capacityGB) {
            reasons.append(Registry.storageLabel(capacityGB) + " is not listed for " + profile.name + ". Check Capacity, not Available storage.")
        }
        return reasons
    }

    var settingsModel: String?
    var capacityGB: Int?
    var askingPrice: Decimal?
    var currency = Locale.current.currency?.identifier ?? "INR"
    var charger = false
    var wifi = false
    var bluetooth = false
    var nfcTag: Bool?
    var wirelessPad = false

    var summary: String {
        [settingsModel, capacityGB.map(Registry.storageLabel)].compactMap { $0 }.joined(separator: " · ")
    }
}

struct DeviceForm: View {
    @Binding var details: DeviceDetails
    @Binding var secondPhone: Bool
    let buying: Bool
    let scope: Scope
    @Environment(\.dismiss) private var dismiss
    @State private var price = ""
    @State private var invalid = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Available accessories") {
                    Toggle("Second phone", isOn: $secondPhone)
                    Toggle("Known-good cable and charger", isOn: $details.charger)
                    Toggle("Trusted Wi-Fi", isOn: $details.wifi)
                    if scope == .full {
                        Toggle("Connected Bluetooth LE accessory", isOn: $details.bluetooth)
                        #if IMETRICS_MANAGED
                        Toggle("NFC test tag (NDEF)", isOn: Binding(get: { details.nfcTag == true }, set: { details.nfcTag = $0 }))
                        #endif
                        Toggle("Wireless charging pad", isOn: $details.wirelessPad)
                    }
                }
                Section {
                    LabeledContent("Device lookup", value: Registry.profile(for: PilotModel.device.model)?.name ??
                                   (PilotModel.device.simulator ? "Simulator" : "Unconfirmed"))
                    Picker("Model", selection: $details.settingsModel) {
                        Text("Other or unknown").tag(nil as String?)
                        ForEach(DeviceDetails.models, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    Picker("Capacity", selection: $details.capacityGB) {
                        Text("Unknown").tag(nil as Int?)
                        ForEach(DeviceDetails.capacities, id: \.self) { Text(Registry.storageLabel($0)).tag(Optional($0)) }
                    }
                } header: {
                    Text("Settings → General → About")
                } footer: {
                    Text("Record only what you can see. These selections cannot enable hardware checks.")
                }
                ForEach(details.discrepancies(identifier: PilotModel.device.model), id: \.self) { message in
                    Label(message, systemImage: "exclamationmark.triangle").font(.subheadline)
                }
                if let profile = Registry.named(details.settingsModel) ?? Registry.profile(for: PilotModel.device.model) {
                    Section("Expected configuration") {
                        ProfileRows(profile: profile)
                    }
                }
                if buying {
                    Section("Asking price · Optional") {
                        TextField("Amount", text: $price).keyboardType(.decimalPad)
                        Picker("Currency", selection: $details.currency) {
                            ForEach(Locale.commonISOCurrencyCodes, id: \.self) { Text($0).tag($0) }
                        }
                        if invalid { Text("Use a positive amount with up to two decimal places.").foregroundStyle(.red) }
                        Text("Price stays off PDF previews.").font(.footnote)
                    }
                }
            }
            .pilotListStyle()
            .navigationTitle("Device details")
            .onAppear { price = details.askingPrice?.formatted(.number.grouping(.never)) ?? "" }
            .interactiveDismissDisabled()
            .toolbar {
                Button("Done") {
                    if !buying || price.isEmpty {
                        details.askingPrice = nil
                    } else {
                        let raw = price.replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: ".")
                        guard raw.wholeMatch(of: #/[0-9]{1,9}(\.[0-9]{1,2})?/#) != nil,
                              let amount = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")), amount > 0 else {
                            invalid = true
                            return
                        }
                        details.askingPrice = amount
                    }
                    dismiss()
                }
            }
        }
    }
}
#endif
