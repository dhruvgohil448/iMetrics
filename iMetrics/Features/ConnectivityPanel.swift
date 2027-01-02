#if DEBUG
import SwiftUI
import CoreBluetooth

struct ConnectivityPanel: View {
    @ObservedObject var model: PilotModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @StateObject private var accessory = AccessoryReader()
    @State private var accessorySave: AccessoryRead?
    @State private var accessorySaved: AccessoryRead?
    @State private var accessories = false
    @State private var kind = ConnectionKind.wifi
    @State private var route = RouteObservation.waiting
    @State private var evidence = ConnectionEvidence.routeOnly
    @State private var request: UUID?
    @State private var returned = false
    @State private var saving = false
    @State private var saved: ConnectionKind?
    private let endpoint = ConnectionReader.endpoint(ProcessInfo.processInfo.environment["IMETRICS_CONNECTIVITY_URL"])

    private var eligible: Bool {
        !PilotModel.device.simulator && model.session?.stopped == false && !model.needsConsent &&
        model.sameEnvironment && !model.running && !model.hot && phase == .active
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Connection", selection: Binding<ConnectionKind?>(
                        get: { accessories ? nil : kind },
                        set: { choice in
                            accessories = choice == nil
                            if let choice { kind = choice }
                            clearProbe()
                        }
                    )) {
                        ForEach(ConnectionKind.allCases) { item in Text(item.rawValue).tag(Optional(item)) }
                        if model.session?.scope == .full { Text("Accessories").tag(ConnectionKind?.none) }
                    }.pickerStyle(.segmented).disabled(saving || accessory.running || accessory.result != nil)
                    if accessories, let session = model.session {
                        accessoryPanel(session)
                    } else {
                        if let saved {
                            Label(saved.rawValue + " observation saved", systemImage: "tray.and.arrow.down")
                                .font(.headline).accessibilityAddTraits(.isHeader)
                            if saved == .wifi && kind == .wifi {
                                Button("Continue to cellular") { kind = .cellular }
                                    .buttonStyle(.borderedProminent).controlSize(.large)
                            }
                        }
                        if PilotModel.device.simulator {
                            Text("Network checks require a physical iPhone.").panel()
                        } else if model.session?.plan.missing[kind.id] != nil {
                            Text("A trusted Wi-Fi network was not selected in setup. You can still check cellular data.").panel()
                        } else {
                            instructions
                            if saving {
                                ProgressView("Saving observation…")
                            } else if eligible {
                                status
                            }
                        }
                    }
                }.pilotSheetContent()
            }
            .background(Theme.background)
            .navigationTitle("Connectivity").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .primaryAction) {
                    Button("Stop for safety") { model.stopBeforeCapture(); dismiss() }.disabled(saving)
                }
            }
        }
        .onAppear {
            if let session = model.session {
                kind = ConnectionKind.next(in: session)
            }
        }
        .onChange(of: model.session?.observations.last?.id) { _, _ in
            if let check = accessorySave, model.session?.observations.last?.attempt.testID == check.rawValue {
                accessorySaved = check
                accessorySave = nil
                saving = false
                accessory.stop()
                return
            }
            guard saving, model.session?.observations.last?.attempt.testID == kind.id else { return }
            saving = false
            saved = kind
        }
        .onChange(of: model.error) { _, error in
            if error != nil { saving = false; dismiss() }
        }
        .onDisappear { accessory.stop() }
        .onChange(of: eligible) { _, allowed in
            if !allowed && phase != .inactive { accessory.stop() }
        }
        .interactiveDismissDisabled(saving)
        .task(id: eligible) {
            guard eligible else { return }
            for await next in ConnectionReader.routes() {
                guard eligible, !Task.isCancelled else { return }
                clearProbe()
                route = next
            }
        }
        .task(id: request) {
            guard let token = request, let endpoint, eligible, route == .active(kind) else { return }
            do {
                let result = try await ConnectionReader.probe(kind, url: endpoint)
                guard !Task.isCancelled, request == token, eligible, route == .active(kind) else { return }
                evidence = result
                request = nil
            } catch { return }
        }
        .onChange(of: kind) { _, _ in saved = nil; clearProbe() }
        .onChange(of: phase) { _, next in
            if next != .active {
                if next == .background { accessory.stop() }
                clearProbe()
                route = .waiting
                returned = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot { clearProbe(); model.stopForThermalState(); dismiss() }
        }
    }

    private func accessoryPanel(_ session: Inspection) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(AccessoryRead.supported.contains(.nfc) ? "Bluetooth & NFC" : "Bluetooth", systemImage: "wave.3.right").font(.headline)
            if session.simulator || PilotModel.device.simulator {
                Text("Accessory checks require a physical iPhone.")
            } else if accessory.running {
                ProgressView(accessory.status)
                ForEach(accessory.options, id: \.identifier) { item in
                    Button(item.name ?? "Unknown") {
                        guard eligible else { return }
                        accessory.choose(item)
                    }.buttonStyle(.bordered).controlSize(.large)
                }
                Button("Cancel check") { accessory.stop() }.frame(minHeight: 44)
            } else if let result = accessory.result {
                Text(accessory.status)
                Button("Save accessory observation") {
                    guard eligible, !model.busy, accessory.result == result else { return }
                    if model.saveObservation(result.rawValue, answer: result.label) {
                        saving = true
                        accessorySave = result
                    } else { accessory.stop("Couldn’t save. Check the inspection and retry.") }
                }.buttonStyle(.borderedProminent).disabled(saving || !eligible)
                Button("Discard reading") { accessory.stop() }.disabled(saving)
            } else {
                if let accessorySaved { Text(accessorySaved.label + " · Saved") }
                if !accessory.status.isEmpty { Text(accessory.status) }
                ForEach(AccessoryRead.supported, id: \.rawValue) { check in
                    let bluetooth = check == .bluetooth
                    if check.included(in: session) {
                        Text(bluetooth ? "Use a connected BLE accessory with a Battery Service." : "Use a known NDEF test tag. Keep payment cards away.")
                            .font(.subheadline)
                        Button(bluetooth ? "Choose Bluetooth accessory" : "Read NFC test tag") {
                            guard eligible, !model.busy else { return }
                            accessorySaved = nil
                            saved = nil
                            clearProbe()
                            accessory.start(check)
                        }.buttonStyle(.bordered).controlSize(.large).disabled(!eligible || saving || request != nil)
                    } else if let missing = session.plan.missing[check.rawValue] {
                        Text(missing.rawValue + " not selected in setup.").font(.footnote)
                    }
                }
            }
        }.panel()
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(kind == .wifi ? "Connect to trusted Wi-Fi" : "Use cellular data",
                  systemImage: kind == .wifi ? "wifi" : "antenna.radiowaves.left.and.right").font(.headline)
            Text(kind == .wifi
                 ? "With permission, join a trusted network in Settings, then return here."
                 : "With permission, turn Wi-Fi off in Settings and check that cellular data is enabled. Return here, then restore your settings when finished. Data charges may apply.")
            Text("No network names, phone numbers or account details are saved.").font(.footnote)
        }.panel()
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 12) {
            if returned && route != .waiting { Text("Welcome back · Route refreshed on return").font(.caption) }
            Text(route.description).font(.headline)
            if route == .active(kind) {
                if let endpoint {
                    Text("Optional internet check sends one small request to \(endpoint.host ?? ""). The server sees your IP address. No inspection details are sent.")
                    if request != nil {
                        ProgressView("Checking internet access…")
                        Button("Cancel request") { clearProbe() }.frame(minHeight: 44)
                    } else {
                        Button("Check internet access") { request = UUID() }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                    }
                } else {
                    Text("Route only. No internet test server is configured.")
                }
            }
            if route != .waiting && request == nil {
                let answer = evidence.answer(for: kind, route: route)
                Text(answer.label).font(.subheadline)
                Text("Hardware remains unverified. Network conditions can affect this result.").font(.footnote)
                Button("Save observation") {
                    guard eligible, !model.busy, request == nil else { return }
                    let current = evidence.answer(for: kind, route: route)
                    saved = nil
                    saving = model.saveObservation(kind.id, answer: current.label)
                }.buttonStyle(.borderedProminent).controlSize(.large)
            }
        }.panel()
    }

    private func clearProbe() {
        request = nil
        evidence = .routeOnly
    }
}
#endif
