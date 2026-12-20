#if DEBUG
import SwiftUI

struct PilotView: View {
    @StateObject private var model = PilotModel()
    @Environment(\.scenePhase) private var phase
    @State private var deleting = false
    @State private var pdf: PilotPDF?

    @State private var renaming = false
    @State private var newName = ""
    @State private var archiving = false
    @State private var settings = false
    @State private var eraseAll = false

    var body: some View {
        TabView(selection: Binding(get: { model.tab }, set: { tab in
            guard !model.busy, model.error == nil else { return }
            if tab == .inspect && model.session == nil {
                model.newInspection()
            } else {
                model.tab = tab
                model.page = tab == .inspect ? .overview : .home
            }
        })) {
            screen(.home)
                .tabItem { Label("Home", systemImage: "house") }.tag(PilotModel.Tab.home)
            screen(model.page == .home ? .overview : model.page)
                .tabItem { Label("Inspect", systemImage: "viewfinder") }.tag(PilotModel.Tab.inspect)
            ReportHistory(model: model).disabled(model.busy || model.error != nil)
                .tabItem { Label("Reports", systemImage: "doc.text") }.tag(PilotModel.Tab.reports)
        }
        .alert("Rename inspection", isPresented: $renaming) {
            TextField("Inspection name", text: $newName)
            Button("Save name") { model.rename(newName) }.disabled(PilotModel.validName(newName) == nil)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Use up to 40 letters, spaces or hyphens. Leave out personal information. Names stay off PDFs.")
        }
        .confirmationDialog("Keep a read-only copy and end this inspection?", isPresented: $archiving, titleVisibility: .visible) {
            Button("Archive and finish", action: model.archive)
        }
        .sheet(isPresented: $settings) {
            NavigationStack {
                List {
                    Section("Privacy") {
                        Text("Pilot data stays in this app. No account or tracking. The PDF preview is for development only.")
                        Button("Delete all inspections", role: .destructive) { eraseAll = true }
                    }
                    Section("Accessibility") {
                        Text("Use Pause or the VoiceOver escape gesture to leave the grid. Skip any step that you cannot complete safely.")
                    }
                    Section("About") {
                        Text("Catalog v\(Catalog.version) · Registry v\(Registry.version)")
                        Text("Independent inspection pilot. Results cannot establish device authenticity or ownership.")
                        Link("Apple Support", destination: URL(string: "https://support.apple.com/")!)
                    }
                }
                .navigationTitle("Settings")
                .toolbar { Button("Done") { settings = false } }
                .confirmationDialog("Delete the active inspection and all archived reports?", isPresented: $eraseAll, titleVisibility: .visible) {
                    Button("Delete all", role: .destructive) { settings = false; model.deleteAll() }
                }
            }
        }
        .tint(Theme.accent)
        .task { await model.load() }
        .onChange(of: phase) { _, new in model.sceneChanged(new) }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.running && model.hot { model.finish(.unavailable) }
        }
        .sheet(item: $pdf) { preview in
            NavigationStack {
                PDFPreview(pdf: preview)
                    .navigationTitle("Development preview")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { pdf = nil } }
            }
        }
        .confirmationDialog("Delete this inspection and its attempts?", isPresented: $deleting) {
            Button("Delete inspection", role: .destructive) { model.delete() }
        }
        .fullScreenCover(isPresented: $model.running) { runner }
    }

    private func screen(_ page: PilotModel.Page) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.margin) {
                    if let error = model.error {
                        Text(error)
                        action("Retry", model.retrySave)
                    } else if model.busy {
                        ProgressView("Updating inspection")
                    } else {
                        content(page)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.margin)
                .padding(.bottom, 16)
            }
            .background(Theme.background)
            .navigationTitle(page == .home ? "iMetrics" : "Inspection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 1) {
                        Text(page == .home ? "iMetrics" : "Inspection").font(.headline)
                        Text(PilotModel.device.simulator ? "Simulator · Development only" : "Development only")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Theme.muted)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
            }
            .toolbar {
                if page == .home {
                    Button("Settings", systemImage: "gearshape") { settings = true }
                        .disabled(model.busy || model.error != nil)
                }
            }
            .id(page)
        }
    }

    private var runner: some View {
        VStack(spacing: 8) {
                HStack {
                    Text("Pilot · \(model.cells.count)/112 · \(model.seconds)s").monospacedDigit()
                    Spacer()
                    Button("Pause") { model.finish(.interrupted) }.frame(minWidth: 60, minHeight: 44)
                }
                TouchCanvas(sample: model.sample, interrupt: { model.finish(.interrupted) })
                    .accessibilityLabel("Touch grid. Trace every outlined cell.")
                Button("Stop for safety", role: .destructive) { model.finish(.unavailable, source: .buyer) }
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .interactiveDismissDisabled()
            .accessibilityAction(.escape) { model.finish(.interrupted) }
    }

    func action(_ label: String, icon: String = "arrow.right", _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack {
                Text(label).font(.headline)
                Spacer()
                Image(systemName: icon).font(.headline).accessibilityHidden(true)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(.white)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    func row(_ title: String, _ icon: String, color: Color = Theme.accent, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            InstrumentRow(title: title, symbol: icon, color: color, chevron: true)
        }.buttonStyle(.plain).accessibilityLabel(title)
    }

    @ViewBuilder func content(_ page: PilotModel.Page) -> some View {
        switch page {
        case .home: home
        case .consent: setup
        case .safety: preflight
        case .overview, .results:
            if let session = model.session { inspection(session, results: page == .results) }
        }
    }

    private var home: some View {
        Group {
            if let session = model.session {
                InstrumentHero(art: session.stopped ? .stop : .phone,
                               eyebrow: session.stopped ? "Safety stop" : "In progress",
                               title: session.title,
                               detail: session.stopped ? "Stop charging and testing. Seek qualified service." :
                                session.modelLabel + " · " + session.created.formatted(date: .abbreviated, time: .omitted))
                if session.stopped {
                    action("View results") { open(true) }
                } else {
                    action("Resume inspection") { open(false) }
                }
                CoveragePanel(report: session.snapshot(at: Date()))
                VStack(spacing: 8) {
                    if !session.stopped {
                        row("View results", "chart.bar.xaxis") { open(true) }
                        Divider()
                    }
                    row("Rename inspection", "pencil") { newName = session.title; renaming = true }
                    Divider()
                    row("Archive inspection", "archivebox") { archiving = true }
                    Divider()
                    row("Delete inspection", "trash", color: .red) { deleting = true }
                }.panel()
            } else {
                InstrumentHero(art: .phone, eyebrow: "Device inspection", title: "Inspect this iPhone",
                               detail: "Check touch response before buying a used phone.")
                InstrumentRow(title: Registry.profile(for: PilotModel.device.model)?.name ??
                                (PilotModel.device.simulator ? "iPhone Simulator" : "Model unconfirmed"),
                              symbol: "iphone", detail: "iOS " + UIDevice.current.systemVersion + "  ·  Development only")
                    .panel()
                Text("Choose a plan").font(.title3.bold()).padding(.top, 4)
                HStack(spacing: 12) {
                    scopeTile(.quick, symbol: "bolt.fill")
                    scopeTile(.full, symbol: "square.grid.2x2.fill")
                }
                action("New inspection", model.newInspection)
                InstrumentRow(title: "Touch pilot only", symbol: "info.circle",
                              detail: "Both plans include a 90-second touch exercise. Hardware results remain unverified.")
                    .padding(.horizontal, 4)
            }
            if let latest = model.library.history.first {
                row("Latest · " + latest.session.title, "doc.text") { model.tab = .reports }.panel()
            }
        }
    }

    private func scopeTile(_ scope: Scope, symbol: String) -> some View {
        let selected = model.scope == scope
        let count = Catalog.all.filter { $0.depth == .quick || (scope == .full && $0.depth == .full) }.count
        return Button {
            model.scope = scope
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: symbol).foregroundStyle(Theme.accent)
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Theme.accent : .secondary)
                }.font(.title3)
                Text(scope.rawValue.capitalized).font(.headline)
                Text("\(count) planned checks").font(.caption).foregroundStyle(Theme.muted)
            }
            .panel()
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(selected ? Theme.accent : .clear, lineWidth: 2))
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func open(_ results: Bool) {
        model.page = results ? .results : .overview
        model.tab = .inspect
    }

    private var setup: some View {
        Group {
            InstrumentHero(art: .shield, eyebrow: "01  /  Setup", title: "Owner permission",
                           detail: "Ask the owner before testing. Let them enter their own credentials.")
            VStack(alignment: .leading, spacing: 12) {
                Text("Purpose").font(.headline)
                Picker("Purpose", selection: $model.preflight.buying) {
                    Text("Buying").tag(true)
                    Text("My phone").tag(false)
                }.pickerStyle(.segmented)
                Text("Inspection plan").font(.headline)
                Picker("Scope", selection: $model.scope) {
                    Text("Quick").tag(Scope.quick)
                    Text("Full").tag(Scope.full)
                }.pickerStyle(.segmented)
                Toggle("Second phone available", isOn: $model.secondPhone)
            }.panel()
            InstrumentRow(title: "Saved on this phone", symbol: "lock.fill",
                          detail: "Model, iOS, consent, answers, times and touch cells. Delete in Settings.")
            action("I have permission", model.grantConsent)
        }
    }

    private var preflight: some View {
        Group {
            InstrumentHero(art: .shield, eyebrow: "02  /  Safety", title: "Check for danger",
                           detail: "If anything seems unsafe, stop here. Do not charge the phone.")
            VStack(spacing: 8) {
                InstrumentRow(title: "Swelling or lifted glass", symbol: "rectangle.compress.vertical")
                Divider()
                InstrumentRow(title: "Excessive heat or unusual smell", symbol: "thermometer.high")
                Divider()
                InstrumentRow(title: "Signs of liquid damage", symbol: "drop")
            }.panel()
            DisclosureGroup {
                Text("Compare the claimed model, capacity and iOS version with Settings → General → About. Keep serial numbers private.")
                    .font(.subheadline).padding(.top, 12)
                Picker("Identity", selection: $model.preflight.identity) {
                    ForEach(Preflight.Identity.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                if model.preflight.buying {
                    Picker("Ownership", selection: $model.preflight.ownership) {
                        ForEach(Preflight.Ownership.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }
            } label: {
                InstrumentRow(title: "Identity and ownership", symbol: "person.text.rectangle")
            }.panel(12)
            action("No danger observed") { model.create(unsafe: false) }
            Button("Stop for safety", role: .destructive) { model.create(unsafe: true) }
                .font(.headline).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(.red)
        }
    }

    @ViewBuilder private func inspection(_ session: Inspection, results: Bool) -> some View {
        let snapshot = session.snapshot(at: Date())
        let stopped = snapshot.verdict == .stop
        if stopped {
            InstrumentHero(art: .stop, eyebrow: "Safety stop", title: "Stop testing",
                           detail: "Disconnect the charger. Have a qualified technician inspect the phone before proceeding.")
        } else if results {
            InstrumentHero(art: .pause, eyebrow: "Partial results", title: "Pause before payment",
                           detail: "Confirm ownership and activation before paying.")
        } else {
            InstrumentHero(art: .touch, eyebrow: "DS-06   /   90 sec", title: "Touch coverage",
                           detail: "Trace each outlined cell. The grid leaves room for system gestures.")
        }
        if session.preflight?.identity == .mismatch {
            InstrumentRow(title: "Identity mismatch", symbol: "exclamationmark.triangle", detail: "Resolve the discrepancy in Settings.", color: .orange).panel()
        }
        if session.preflight?.buying == true && session.preflight?.ownership == .refused {
            InstrumentRow(title: "Seller refused ownership evidence", symbol: "person.crop.circle.badge.exclamationmark", detail: "Pause payment.", color: .orange).panel()
        }
        if !stopped {
            if !model.sameEnvironment {
                Text("The device environment changed. Archive this session and start a new inspection.").panel()
            } else if model.needsConsent {
                Text("Ask the owner before resuming. Touch cells and timestamps stay on this device.").panel()
                action("I have permission", model.grantConsent)
            } else {
                if results {
                    touchHistory(session)
                } else {
                    InstrumentRow(title: "Before you start", symbol: "hand.raised",
                                  detail: "Confirm permission and check for swelling, liquid damage or heat. Pause if interrupted.").panel()
                }
                action(session.records.isEmpty ? "Start touch check" : "Retry touch check", icon: "hand.draw") {
                    model.prepare(skip: false)
                }
                HStack {
                    Button("Stop for safety") { model.stopBeforeCapture() }.foregroundStyle(.red)
                    Spacer()
                    Button("Skip touch check") { model.prepare(skip: true) }.foregroundStyle(Theme.accent)
                }.font(.subheadline.weight(.medium)).frame(minHeight: 44).padding(.horizontal, 8)
            }
        }
        CoveragePanel(report: snapshot)
        if stopped {
            VStack(alignment: .leading, spacing: 10) {
                Text("What needs attention").font(.headline)
                InstrumentRow(title: session.safetyStop || session.records.last?.stopSource == .buyer ? "Safety concern reported" : "Safety limit reached",
                              symbol: "exclamationmark.triangle.fill", detail: "Active checks are blocked for this session.", color: .red)
                Divider()
                InstrumentRow(title: "Ownership and handover", symbol: "person.badge.clock",
                              detail: "Unverified. Wait to pay until you can confirm both.", color: .orange)
            }.panel()
        }
        if !results || stopped { touchHistory(session) }
        VStack(spacing: 8) {
            row("Preview development PDF", "doc.richtext") { pdf = PilotPDF(session: session, at: Date()) }
            Divider()
            DisclosureGroup {
                let plan = session.plan
                ForEach(plan.selected, id: \.self) { id in
                    let name = Catalog.all.first { $0.id == id }?.name ?? id
                    VStack(alignment: .leading, spacing: 4) {
                        Text(id + "  " + name).font(.subheadline.weight(.medium))
                        Text(plan.unavailable[id]?.label ?? "Unverified").font(.caption).foregroundStyle(Theme.muted)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                }
            } label: {
                InstrumentRow(title: "Selected checks", symbol: "checklist")
            }
        }.panel()
        Text("Development only · " + session.modelLabel + " · iOS " + session.os)
            .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
    }

    @ViewBuilder private func touchHistory(_ session: Inspection) -> some View {
        if !session.records.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Touch attempts").font(.headline)
                ForEach(session.records.reversed()) { record in
                    Text(record.summary).font(.subheadline.weight(.medium))
                    Text(record.finished.formatted()).font(.caption).foregroundStyle(Theme.muted)
                }
                if let previous = session.records.last, !previous.cells.isEmpty, previous.cells.count < 112 {
                    Text("Previous gaps · outlined cells").font(.subheadline)
                    Canvas { context, size in
                        let w = size.width / 8
                        let h = size.height / 14
                        for index in TouchGrid.cells {
                            let rect = CGRect(x: CGFloat(index % 8) * w, y: CGFloat(index / 8) * h, width: w, height: h)
                            let path = Path(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerRadius: 2)
                            if previous.cells.contains(index) {
                                context.fill(path, with: .color(Theme.accent))
                            } else {
                                context.stroke(path, with: .color(Theme.ink))
                            }
                        }
                    }
                    .frame(width: 144, height: 252)
                    .accessibilityLabel("Rows with missed cells")
                    .accessibilityValue(Set(TouchGrid.cells.subtracting(previous.cells).map { $0 / 8 + 1 })
                        .sorted().map(String.init).joined(separator: ", "))
                }
            }.panel()
        }
    }
}

extension Availability {
    var label: String {
        switch self {
        case .missingAccessory: "Second phone needed"
        case .unknownModel: "Model unverified"
        case .incompatibleOS: "OS incompatible"
        case .awaitingValidation: "Awaiting validation"
        case .confirmedAbsent: "Feature absent"
        }
    }
}
#endif
