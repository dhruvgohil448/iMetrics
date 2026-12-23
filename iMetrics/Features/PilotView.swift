#if DEBUG
import SwiftUI

struct PilotView: View {
    @StateObject private var model = PilotModel()
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var phase
    @State private var biometrics = false
    private enum ScreenAction { case touch, skip, colors }
    @State private var screenAction: ScreenAction?
    @State private var motion = false
    @State private var voice = false
    @State private var camera = false
    @State private var power = false
    @State private var showDetails = false
    @State private var showDisplay = false
    @State private var showPlan = false
    @State private var walkthrough = false
    @State private var showGuides = false
    @State private var deleting = false
    @State private var pdf: PilotPDF?

    @State private var renaming = false
    @State private var newName = ""
    @State private var archiving = false
    @State private var settings = false
    @State private var eraseAll = false

    var body: some View {
        Group {
            if model.tab == .reports {
                ReportHistory(model: model)
            } else {
                screen(model.tab == .home ? .home : model.page)
            }
        }
        .fontDesign(.rounded)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PilotDock(model: model).padding(.top, 8)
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
        .sheet(isPresented: $biometrics) { BiometryPanel(model: model) }
        .sheet(isPresented: $voice) { VoiceCheck(model: model) }
        .sheet(isPresented: $camera) { CameraCheck(model: model) }
        .sheet(isPresented: $power) {
            NavigationStack {
                ScrollView { DeviceReadings(model: model).padding() }
                    .background(Theme.background)
                    .navigationTitle("Battery & device")
                    .toolbar { Button("Done") { power = false } }
            }
        }
        .sheet(isPresented: $motion) { MotionPanel(model: model) }
        .sheet(isPresented: $showDetails) {
            DeviceForm(details: $model.details, secondPhone: $model.secondPhone, buying: model.preflight.buying)
        }
        .confirmationDialog("Which screen are you using?", isPresented: Binding(
            get: { screenAction != nil }, set: { if !$0 { screenAction = nil } }
        ), titleVisibility: .visible, presenting: screenAction) { action in
            ForEach(InspectionScreen.allCases, id: \.self) { screen in
                Button(screen.rawValue + " display") {
                    model.screen = screen
                    begin(action)
                }
            }
        } message: { _ in
            Text("Review each display separately. Keep the phone in the same position until you finish this check.")
        }
        .sheet(isPresented: $showDisplay) { DisplayGuide(model: model) }
        .sheet(isPresented: $showPlan) {
            if let session = model.session {
                ScopeView(report: session.snapshot(at: Date()), session: session)
            }
        }
        .sheet(isPresented: $walkthrough) { GuidedWalkthrough(model: model) }
        .sheet(isPresented: $showGuides) { GuideList(model: model) }
        .sheet(isPresented: $settings) {
            NavigationStack {
                List {
                    Section("Privacy") {
                        NavigationLink("How your data is used") { PrivacyNotice() }
                        Text("No account or tracking. Device backups may include saved inspections.")
                        Button("Delete all inspections", role: .destructive) { eraseAll = true }
                    }
                    Section("Accessibility") {
                        Text("Use Pause or the VoiceOver escape gesture to leave the grid. Skip any step that you cannot complete safely.")
                    }
                    Section("About") {
                        NavigationLink("Welcome tour") { WelcomeView { settings = false } }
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
        .sheet(item: $pdf) { preview in DevelopmentPreview(pdf: preview) }
        .confirmationDialog("Delete this inspection and its attempts?", isPresented: $deleting) {
            Button("Delete inspection", role: .destructive) { model.delete() }
        }
        .fullScreenCover(isPresented: $model.running) { runner }
    }

    private func screen(_ page: PilotModel.Page) -> some View {
        let dashboard = page == .home && model.session == nil && !model.busy && model.error == nil
        return ScrollView {
            if dashboard {
                Dashboard(model: model) { settings = true }
                    .padding(.bottom, 20)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    BrandHeader(showEnvironment: true) { settings = true }
                        .disabled(model.busy || model.error != nil)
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
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 24)
            }
        }
        .background(alignment: .top) {
            if dashboard {
                VStack(spacing: 0) {
                    Theme.peach.frame(height: 120)
                    Spacer()
                }.ignoresSafeArea(edges: .top)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.solid)
        .id(page)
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
            .foregroundStyle(Theme.inverse)
            .background(Theme.solid, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    func row(_ title: String, _ icon: String, color: Color = Theme.solid, _ perform: @escaping () -> Void) -> some View {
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
                let savedReport = session.snapshot(at: Date())
                let blocked = savedReport.verdict == .doNotProceed
                InstrumentHero(art: session.stopped || blocked ? .stop : .phone,
                               eyebrow: session.stopped ? "Safety stop" : blocked ? "Do not proceed" : "In progress",
                               title: session.title,
                               detail: session.stopped ? "Stop charging and testing. Seek qualified service." :
                                session.modelLabel + " · " + session.created.formatted(date: .abbreviated, time: .omitted))
                if session.stopped {
                    action("View results") { open(true) }
                } else {
                    let progress = GuideProgress(session)
                    if !blocked, model.sameEnvironment, !model.needsConsent, let next = progress.next {
                        InstrumentRow(title: "Next · " + next.title, symbol: "bookmark",
                                      detail: progress.summary).panel(12)
                    }
                    action("Resume inspection") { open(false) }
                }
                CoveragePanel(report: savedReport)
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
            }
            if let latest = model.library.history.first {
                row("Latest · " + latest.session.title, "doc.text") { model.tab = .reports }.panel()
            }
        }
    }

    private func open(_ results: Bool) {
        model.page = results ? .results : .overview
        model.tab = .inspect
    }

    private var setup: some View {
        Group {
            InstrumentHero(art: .consent, eyebrow: "01  /  Setup", title: "Owner permission",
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
                Divider()
                row("Device & purchase details", "iphone") { showDetails = true }
                if !model.details.summary.isEmpty { Text(model.details.summary).font(.footnote) }
            }.panel()
            InstrumentRow(title: "Saved on this phone", symbol: "lock.fill",
                          detail: "Device details, price, consent, answers, times and touch cells. Backups may include these. Delete in Settings.")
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
            let choices = typeSize > .xLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 8))
            choices {
                Button("Stop for safety") { model.create(unsafe: true) }
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.coral, in: Capsule())
                Button("No danger observed") { model.create(unsafe: false) }
                    .font(.subheadline.bold()).foregroundStyle(Theme.inverse)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.solid, in: Capsule())
            }
            .buttonStyle(.plain)
            .multilineTextAlignment(.center)
        }
    }

    private func chooseScreen(_ action: ScreenAction) {
        if model.dualDisplay { screenAction = action } else { begin(action) }
    }

    private func begin(_ action: ScreenAction) {
        switch action {
        case .colors: showDisplay = true
        case .touch: model.prepare(skip: false)
        case .skip: model.prepare(skip: true)
        }
    }

    private func checkTile(_ title: String, _ symbol: String, _ detail: String, _ color: Color,
                           perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Image(systemName: symbol).font(.headline)
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.caption)
                }
                Text(title).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(.caption).foregroundStyle(Theme.muted)
            }
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(color, in: RoundedRectangle(cornerRadius: 20))
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityValue(detail)
    }

    @ViewBuilder private func inspection(_ session: Inspection, results: Bool) -> some View {
        let snapshot = session.snapshot(at: Date())
        let stopped = snapshot.verdict == .stop
        let progress = GuideProgress(session)
        let canGuide = model.sameEnvironment && !model.needsConsent && snapshot.verdict != .doNotProceed && !stopped
        if stopped {
            InstrumentHero(art: .stop, eyebrow: "Safety stop", title: "Stop testing",
                           detail: "Disconnect the charger. Have a qualified technician inspect the phone before proceeding.")
        } else if snapshot.verdict == .doNotProceed {
            InstrumentHero(art: .stop, eyebrow: "Purchase blocker", title: "Do not proceed",
                           detail: "Do not pay. Review the confirmed restriction or external result below.")
        } else if results {
            InstrumentHero(art: .pause, eyebrow: "Partial results", title: "Pause before payment",
                           detail: "Confirm ownership and activation before paying.")
        } else if canGuide, let next = progress.next {
            VStack(alignment: .leading, spacing: 8) {
                Text(session.scope.rawValue.capitalized + " · Next · " + next.title)
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                action(progress.recorded == 0 ? "Start guided checks" : "Continue guided checks") { walkthrough = true }
            }.padding(14).background(Theme.lilac, in: RoundedRectangle(cornerRadius: Theme.radius))
        } else {
            InstrumentHero(art: .touch, eyebrow: session.scope.rawValue.capitalized + " inspection",
                           title: "Inspection overview", detail: "Review unresolved items before paying.")
        }
        if session.preflight?.identity == .mismatch {
            InstrumentRow(title: "Identity mismatch", symbol: "exclamationmark.triangle", detail: "Resolve the discrepancy in Settings.", color: .orange).panel()
        }
        if session.preflight?.buying == true && session.preflight?.ownership == .refused {
            InstrumentRow(title: "Seller refused ownership evidence", symbol: "person.crop.circle.badge.exclamationmark", detail: "Pause payment.", color: .orange).panel()
        }
        if !stopped && !session.observations.isEmpty {
            FindingsPanel(report: snapshot)
        }
        if !stopped {
            if !model.sameEnvironment {
                Text("The device environment changed. Archive this session and start a new inspection.").panel()
            } else if model.needsConsent {
                Text("Ask the owner before resuming. Touch cells and timestamps stay on this device.").panel()
                action("I have permission", model.grantConsent)
            } else {
                if results && canGuide && progress.next != nil {
                    action(progress.recorded == 0 ? "Start guided checks" : "Continue guided checks") { walkthrough = true }
                }
                HStack {
                    Text("Device checks").font(.headline)
                    Spacer()
                    Button("Stop for safety") { model.stopBeforeCapture() }.foregroundStyle(.red).frame(minHeight: 44)
                }.font(.subheadline.weight(.medium)).frame(minHeight: 44).padding(.horizontal, 8)
                let columns = typeSize.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 150), spacing: 10)]
                LazyVGrid(columns: columns, spacing: 10) {
                    checkTile("Guided checks", "checklist", progress.summary, Theme.surface) { showGuides = true }
                    let reviewed = Set(session.observations.map { $0.attempt.testID }).intersection(["CA-01", "CA-04"]).count
                    checkTile("Camera", "camera", reviewed == 0 ? "Rear & front" : "\(reviewed) of 2 recorded", Theme.peach) { camera = true }
                    checkTile("Motion sensors", "gyroscope", session.scope == .full ? "Tilt & rotation" : "Accelerometer", Theme.mint) { motion = true }
                    checkTile("Biometric check", "faceid", "Face ID or Touch ID", Theme.surface) { biometrics = true }
                    checkTile("Display colors", "circle.hexagongrid", model.dualDisplay ? "Outer \(session.viewedPatterns(on: .outer))/6 · Inner \(session.viewedPatterns(on: .inner))/6" : "\(session.viewedPatterns) of 6 viewed", Theme.surface) { chooseScreen(.colors) }
                    checkTile("Battery & device", "battery.75percent", "Power & heat", Theme.yellow) { power = true }
                    let touch = model.dualDisplay ? "Touch check" : session.records.isEmpty ? "Start touch check" : "Retry touch check"
                    checkTile(touch, "hand.draw", "Trace grid · 90 sec", Theme.lilac) { chooseScreen(.touch) }
                    checkTile("Mic & speaker", "waveform", "Record & listen", Theme.peach) { voice = true }
                }
                Button("Skip touch check") { chooseScreen(.skip) }.foregroundStyle(Theme.accent).frame(minHeight: 44)
                if results { touchHistory(session) }
            }
        }
        if !session.displayHistory.isEmpty {
            DisclosureGroup("Display observations") {
                ForEach(session.displayHistory.reversed()) { observation in
                    Text(observation.summary + " · " + observation.observedAt.formatted())
                        .font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                }
            }.panel()
        }
        if !session.observations.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Recorded observations").font(.headline)
                ObservationHistory(records: Array(session.observations.suffix(3)))
                if session.observations.count > 3 {
                    DisclosureGroup("Earlier observations") {
                        ObservationHistory(records: Array(session.observations.dropLast(3)))
                    }
                }
            }.panel()
        }
        if let details = session.deviceDetails, !details.summary.isEmpty || details.askingPrice != nil {
            VStack(alignment: .leading, spacing: 6) {
                Text("Buyer-entered details").font(.headline)
                if !details.summary.isEmpty { Text(details.summary) }
                if let amount = details.askingPrice { Text(amount.formatted(.currency(code: details.currency))) }
            }.panel()
        }
        CoveragePanel(report: snapshot)
        if stopped {
            VStack(alignment: .leading, spacing: 10) {
                Text("What needs attention").font(.headline)
                InstrumentRow(title: session.safetyStop || session.records.last?.stopSource == .buyer || session.observations.last?.attempt.finding == .unsafe ? "Safety concern reported" : "Safety limit reached",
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
            row("Review inspection plan", "checklist") { showPlan = true }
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
#endif
