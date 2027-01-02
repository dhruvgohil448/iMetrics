#if DEBUG
import SwiftUI

struct PilotView: View {
    @StateObject private var model = PilotModel()
    @StateObject private var premium = PremiumAccess()
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var phase
    @State private var biometrics = false
    private enum ScreenAction { case touch, skip, colors }
    @State private var screenAction: ScreenAction?
    @State private var motion = false
    @State private var voice = false
    @State private var camera = false
    @State private var connectivity = false
    @State private var power = false
    @State private var showDetails = false
    @State private var showDisplay = false
    @State private var showPlan = false
    @State private var handover = false
    @State private var walkthrough = false
    @State private var showGuides = false
    @State private var discardSetup = false
    @State private var deleting = false
    @State private var pdf: PilotPDF?

    @State private var renaming = false
    @State private var newName = ""
    @State private var archiving = false
    @State private var settings = false
    @State private var eraseAll = false
    @State private var windowSize: CGSize = .zero
    @State private var asymmetricInsets = false

    private var compactLandscape: Bool {
        windowSize.height > 0 && windowSize.height < 520 && windowSize.width > windowSize.height
    }

    var body: some View {
        Group {
            if model.tab == .reports {
                ReportHistory(model: model) { settings = true }
            } else {
                screen(model.tab == .home ? .home : model.page)
            }
        }
        .floatingPilotDock(fullWidth: asymmetricInsets || !compactLandscape, compactLandscape: compactLandscape) {
            PilotDock(model: model)
        }
        .environment(\.pilotCompactLandscape, compactLandscape)
        .environment(\.pilotAsymmetricInsets, asymmetricInsets)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { windowSize = geo.size }
                    .onChange(of: geo.size) { _, next in windowSize = next }
            }
            .ignoresSafeArea()
        }
        .background {
            GeometryReader { safe in
                let asymmetric = abs(safe.safeAreaInsets.leading - safe.safeAreaInsets.trailing) > 1
                Color.clear
                    .onAppear { asymmetricInsets = asymmetric }
                    .onChange(of: asymmetric) { _, next in asymmetricInsets = next }
            }
        }
        .fontDesign(.rounded)
        .background(Theme.background.ignoresSafeArea())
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
        .sheet(isPresented: $connectivity) { ConnectivityPanel(model: model) }
        .sheet(isPresented: $power) {
            NavigationStack {
                ScrollView { DeviceReadings(model: model).pilotSheetContent() }
                    .background(Theme.background)
                    .navigationTitle("Battery & device")
                    .toolbar { Button("Done") { power = false } }
            }
        }
        .sheet(isPresented: $motion) { MotionPanel(model: model) }
        .sheet(isPresented: $showDetails) {
            DeviceForm(details: $model.details, secondPhone: $model.secondPhone, buying: model.preflight.buying, scope: model.scope)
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
        .sheet(isPresented: $handover) {
            if let session = model.session { HandoverGuide(session: session) }
        }
        .sheet(isPresented: $showPlan) {
            if let session = model.session {
                ScopeView(report: session.snapshot(at: Date()), session: session)
            }
        }
        .sheet(isPresented: $walkthrough) { GuidedWalkthrough(model: model) }
        .sheet(isPresented: $showGuides) { GuideList(model: model) }
        .task { await premium.observe() }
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
                        NavigationLink("Manual buyer checklist") { BuyerChecklistView(access: premium) }
                        NavigationLink("Premium & account") { PremiumView(access: premium) }
                        NavigationLink("Welcome tour") { WelcomeView { settings = false } }
                        Text("Catalog v\(Catalog.version) · Registry v\(Registry.version)")
                        Text("Independent inspection pilot. Results cannot establish device authenticity or ownership.")
                        Link("Apple Support", destination: URL(string: "https://support.apple.com/")!)
                    }
                }
                .pilotListStyle()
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
        .confirmationDialog("Discard setup and device details?", isPresented: $discardSetup, titleVisibility: .visible) {
            Button("Discard setup", role: .destructive) { model.discardSetup() }
        }
        .confirmationDialog("Delete this inspection and its attempts?", isPresented: $deleting) {
            Button("Delete inspection", role: .destructive) { model.delete() }
        }
        .fullScreenCover(isPresented: $model.running) { runner }
    }

    private func screen(_ page: PilotModel.Page) -> some View {
        let dashboard = page == .home && model.session == nil && !model.busy && model.error == nil
        return Group {
            if dashboard {
                Dashboard(model: model) { settings = true }
            } else {
                PilotPage(title: page == .results ? "Results" : page == .home ? "iMetrics" : "Inspection",
                          subtitle: PilotModel.device.simulator ? "Simulator · Development only" : "Development only",
                          settings: { settings = true }) { layout in
                    ScrollView {
                        VStack(alignment: .leading, spacing: layout.spacing) {
                            if let error = model.error {
                                Text(error)
                                action("Retry", model.retrySave)
                            } else if model.busy && model.session == nil {
                                ProgressView("Updating inspection")
                            } else {
                                content(page, layout: layout).disabled(model.busy)
                                if page == .consent || page == .safety {
                                    Button("Discard setup", role: .destructive) { discardSetup = true }
                                        .frame(minHeight: 44)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, layout.margin)
                        .padding(.top, layout.spacing)
                        .padding(.bottom, 24)
                    }
                    .pilotScrollEdgeSoftBottom()
                }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.solid)
        .id(page)
    }

    private var pinchHandler: ((PinchObservation) -> Void)? {
        guard model.session?.scope == .full else { return nil }
        return { observation in model.observePinch(observation) }
    }

    @State private var controlsBelow = false

    private var runner: some View {
        TouchCanvas(retryGaps: model.retryGaps, onPinch: pinchHandler,
                    sample: model.sample, interrupt: { model.finish(.interrupted) })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("touch-grid")
            .accessibilityLabel("Touch grid. Trace every outlined cell.")
            .accessibilityValue("\(TouchGrid.cells.count - model.cells.count) squares remaining")
            .ignoresSafeArea()
            .overlay(alignment: controlsBelow ? .bottom : .top) {
                touchControls
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
            }
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            .interactiveDismissDisabled()
            .accessibilityAction(.escape) { model.finish(.interrupted) }
            .onDisappear { controlsBelow = false }
    }

    private var touchControls: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text("\(model.cells.count)/112 · \(model.seconds)s")
                    .font(.subheadline.bold()).monospacedDigit()
                Spacer(minLength: 0)
                Button { controlsBelow.toggle() } label: {
                    Image(systemName: controlsBelow ? "arrow.up.to.line" : "arrow.down.to.line")
                        .frame(width: 44, height: 44)
                }.accessibilityLabel("Move controls")
                Button("Pause") { model.finish(.interrupted) }
                    .frame(minWidth: 52, minHeight: 44)
                Button(role: .destructive) { model.finish(.unavailable, source: .buyer) } label: {
                    Image(systemName: "stop.circle.fill").font(.title2).frame(width: 44, height: 44)
                }.accessibilityLabel("Stop for safety")
            }
            Group {
                Text(model.retryGaps.isEmpty ? "Slide your finger over every square." :
                     "Dots mark previous gaps. Trace every square again.")
                if model.session?.scope == .full {
                    Text(model.pinch.releasedPinch
                         ? "Pinch recorded · Peak contacts: \(model.pinch.peak)"
                         : "Pinch with two fingers and lift both · Peak contacts: \(model.pinch.peak)")
                }
            }
            .font(.footnote.monospacedDigit())
            .multilineTextAlignment(.center)
            .allowsHitTesting(false)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 12).padding(.bottom, 10)
        .frame(maxWidth: 440)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.12), radius: 5)
    }

    func action(_ label: String, icon: String = "arrow.right", compact: Bool = false, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack {
                Text(label).font(compact ? .subheadline.bold() : .headline)
                Spacer()
                Image(systemName: icon).font(compact ? .subheadline.bold() : .headline).accessibilityHidden(true)
            }
            .padding(.horizontal, compact ? 16 : 20)
            .frame(maxWidth: .infinity, minHeight: compact ? 48 : 56)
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

    @ViewBuilder func content(_ page: PilotModel.Page, layout: PilotLayout) -> some View {
        switch page {
        case .home: home(layout)
        case .consent: setup(layout)
        case .safety: preflight(layout)
        case .firstChecks:
            if let session = model.session {
                if model.sameEnvironment && !model.needsConsent && !session.stopped {
                    FirstChecksView(model: model, session: session, layout: layout,
                                    startTouch: { chooseScreen(.touch) }, skipTouch: { chooseScreen(.skip) })
                } else {
                    inspection(session, results: true, layout: layout)
                }
            }
        case .afterTouch:
            if let session = model.session {
                if model.sameEnvironment, PilotModel.resumePage(for: session) == .afterTouch,
                   let last = session.records.last {
                    touchFollowUp(session, last: last, layout: layout)
                } else {
                    inspection(session, results: true, layout: layout)
                }
            }
        case .overview, .results:
            if let session = model.session { inspection(session, results: page == .results, layout: layout) }
        }
    }

    private func home(_ layout: PilotLayout) -> some View {
        Group {
            if let session = model.session {
                let savedReport = session.snapshot(at: Date())
                let blocked = savedReport.verdict == .doNotProceed
                let compact = layout.compactLandscape
                layout.pair {
                    VStack(alignment: .leading, spacing: layout.spacing) {
                        InstrumentHero(art: session.stopped || blocked ? .stop : .phone,
                                       eyebrow: session.stopped ? "Safety stop" : blocked ? "Do not proceed" : "In progress",
                                       title: session.title,
                                       detail: session.stopped ? "Stop charging and testing. Seek qualified service." :
                                        session.modelLabel + " · " + session.created.formatted(date: .abbreviated, time: .omitted),
                                       compact: compact)
                        if session.stopped {
                            action("View results", compact: compact) { open(true) }
                        } else {
                            let progress = GuideProgress(session)
                            if !blocked, model.sameEnvironment, !model.needsConsent, let next = progress.next {
                                let title = switch PilotModel.resumePage(for: session) {
                                case .firstChecks: FirstChecks(session).title
                                case .afterTouch: "Check display colors"
                                default: next.title
                                }
                                InstrumentRow(title: "Next · " + title, symbol: "bookmark",
                                              detail: progress.summary).panel(compact ? 10 : 12)
                            }
                            action("Resume inspection", compact: compact) { open(false) }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: layout.spacing) {
                        CoveragePanel(report: savedReport, compact: compact)
                        VStack(spacing: compact ? 4 : 8) {
                            if !session.stopped {
                                row("View results", "chart.bar.xaxis") { open(true) }
                                Divider()
                            }
                            row("Rename inspection", "pencil") { newName = session.title; renaming = true }
                            Divider()
                            row("Archive inspection", "archivebox") { archiving = true }
                            Divider()
                            row("Delete inspection", "trash", color: .red) { deleting = true }
                        }.panel(compact ? 12 : 16)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let latest = model.library.history.first {
                row("Latest · " + latest.session.title, "doc.text") { model.tab = .reports }.panel()
            }
        }
    }

    private func open(_ results: Bool) {
        guard let session = model.session else { return }
        model.page = results ? .results : PilotModel.resumePage(for: session)
        model.tab = .inspect
    }

    private func setup(_ layout: PilotLayout) -> some View {
        let compact = layout.compactLandscape
        let buying = model.preflight.buying
        let title = buying ? "Owner permission" : "Check your phone"
        let instruction = buying ? "Ask the owner before testing. Let them enter their own credentials." :
            "Start with the screen and frame. You can pause and come back to your answers."
        let consent = buying ? "I have permission" : "I agree to start"
        let detailsPanel = VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            let pickers = (layout.wide && !compact) ? AnyLayout(HStackLayout(alignment: .top, spacing: layout.gap))
                                                     : AnyLayout(VStackLayout(alignment: .leading, spacing: compact ? 8 : 14))
            pickers {
                VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                    Text("Purpose").font(compact ? .subheadline.bold() : .headline)
                    Picker("Purpose", selection: $model.preflight.buying) {
                        Text("Buying").tag(true)
                        Text("My phone").tag(false)
                    }.pickerStyle(.segmented)
                }
                VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                    Text("Inspection plan").font(compact ? .subheadline.bold() : .headline)
                    Picker("Scope", selection: $model.scope) {
                        Text("Quick").tag(Scope.quick)
                        Text("Full").tag(Scope.full)
                    }.pickerStyle(.segmented)
                }
            }
            Text(model.scope == .quick ? "About 5–8 minutes of active checks" : "About 20–30 minutes of active checks")
                .font(.footnote).foregroundStyle(Theme.muted)
            Divider()
            let detailsTitle = buying ? "Device & purchase details" : "Device details"
            Button { showDetails = true } label: {
                InstrumentRow(title: detailsTitle, symbol: "iphone",
                              detail: "Choose accessories for extra checks", chevron: true)
            }.buttonStyle(.plain).accessibilityLabel(detailsTitle)
                .accessibilityHint("Choose accessories for extra checks")
            if !model.details.summary.isEmpty { Text(model.details.summary).font(.footnote) }
        }.panel(compact ? 14 : layout.wide ? 20 : 16)

        return Group {
            if compact && layout.wide {
                layout.pair {
                    VStack(alignment: .leading, spacing: 10) {
                        InstrumentHero(art: .consent, eyebrow: "01  /  Setup", title: title,
                                       detail: instruction,
                                       compact: true)
                        action(consent, compact: true, model.grantConsent)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 10) {
                        detailsPanel
                        InstrumentRow(title: "Saved on this phone", symbol: "lock.fill",
                                      detail: "Device details, price, consent, answers, times and touch cells. Backups may include these. Delete in Settings.")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                InstrumentHero(art: .consent, eyebrow: "01  /  Setup", title: title,
                               detail: instruction,
                               compact: compact)
                detailsPanel
                layout.pair {
                    InstrumentRow(title: "Saved on this phone", symbol: "lock.fill",
                                  detail: "Device details, price, consent, answers, times and touch cells. Backups may include these. Delete in Settings.")
                    action(consent, compact: compact, model.grantConsent)
                        .frame(maxWidth: layout.wide ? 300 : .infinity)
                }
            }
        }
    }

    private func preflight(_ layout: PilotLayout) -> some View {
        let compact = layout.compactLandscape
        let choices = typeSize > .xLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: layout.gap))
        let actionButtons = choices {
            Button("Stop for safety") { model.create(unsafe: true) }
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity, minHeight: compact ? 48 : 56)
                .background(Theme.coral, in: Capsule())
            Button("No danger observed") { model.create(unsafe: false) }
                .font(.subheadline.bold()).foregroundStyle(Theme.inverse)
                .frame(maxWidth: .infinity, minHeight: compact ? 48 : 56)
                .background(Theme.solid, in: Capsule())
        }
        .buttonStyle(.plain)
        .multilineTextAlignment(.center)

        let dangerList = VStack(spacing: compact ? 4 : 8) {
            InstrumentRow(title: "Swelling or lifted glass", symbol: "rectangle.compress.vertical")
            Divider()
            InstrumentRow(title: "Excessive heat or unusual smell", symbol: "thermometer.high")
            Divider()
            InstrumentRow(title: "Signs of liquid damage", symbol: "drop")
        }.panel(compact ? 12 : 16)

        let identityGroup = DisclosureGroup {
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

        return Group {
            if compact && layout.wide {
                layout.pair {
                    VStack(alignment: .leading, spacing: 10) {
                        InstrumentHero(art: .shield, eyebrow: "02  /  Safety", title: "Check for danger",
                                       detail: "If anything seems unsafe, stop here. Do not charge the phone.",
                                       compact: true)
                        actionButtons
                        if model.preflight.buying { identityGroup }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    dangerList
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                InstrumentHero(art: .shield, eyebrow: "02  /  Safety", title: "Check for danger",
                               detail: "If anything seems unsafe, stop here. Do not charge the phone.",
                               compact: compact)
                layout.pair {
                    dangerList
                    if model.preflight.buying { identityGroup }
                }
                actionButtons
            }
        }
    }

    private func touchFollowUp(_ session: Inspection, last: TouchRecord, layout: PilotLayout) -> some View {
        VStack(alignment: .leading, spacing: layout.spacing) {
            HStack {
                Button("All checks", systemImage: "square.grid.2x2") { model.page = .overview }
                Spacer()
                Button("Stop for safety", role: .destructive) { model.stopBeforeCapture() }
            }.font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            layout.pair {
                VStack(alignment: .leading, spacing: 12) {
                    Text(last.reason == .skipped ? "Touch skipped" : "Touch attempt saved")
                        .font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text(last.summary).font(.headline)
                    Text("Touch remains unverified. You can try again or move on to the display.")
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18).background(Theme.lilac, in: RoundedRectangle(cornerRadius: Theme.radius))
                VStack(alignment: .leading, spacing: 10) {
                    Text("Next · Display colors").font(.headline)
                    Text("Look for spots, lines or uneven color on six solid backgrounds.")
                    action("Check display colors", compact: layout.compactLandscape) { chooseScreen(.colors) }
                    Button("Retry touch check") { chooseScreen(.touch) }.frame(maxWidth: .infinity, minHeight: 44)
                }.panel()
            }
            HStack {
                Button("Pause") { model.switchTab(.home) }
                Spacer()
                Button("View results") { model.page = .results }
            }.frame(minHeight: 44)
            if session.records.count > 1 || !last.cells.isEmpty {
                DisclosureGroup("Review touch attempts") { touchHistory(session) }.panel()
            }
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

    private func checkTile(_ layout: PilotLayout, _ title: String, _ symbol: String, _ detail: String, _ color: Color,
                           perform: @escaping () -> Void) -> some View {
        let compact = layout.compactHeight
        return Button(action: perform) {
            VStack(alignment: .leading, spacing: compact ? 3 : 5) {
                let label = Text(title).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Image(systemName: symbol).font(compact ? .subheadline : .headline)
                    if compact {
                        label
                    } else {
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.caption.bold())
                            .frame(width: 24, height: 24).background(Theme.solid.opacity(0.08), in: Circle())
                    }
                }
                if !compact { label }
                Text(detail).font(.caption).foregroundStyle(Theme.solid.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, compact ? 10 : 14).padding(.vertical, compact ? 9 : 11)
            .frame(maxWidth: .infinity, minHeight: compact ? 62 : 96, alignment: .leading)
            .background(color, in: RoundedRectangle(cornerRadius: compact ? 20 : 24))
            .multilineTextAlignment(.leading)
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityValue(detail)
    }

    @ViewBuilder private func inspection(_ session: Inspection, results: Bool, layout: PilotLayout) -> some View {
        let snapshot = session.snapshot(at: Date())
        let buying = session.preflight?.buying != false
        let stopped = snapshot.verdict == .stop
        let progress = GuideProgress(session)
        let canGuide = model.sameEnvironment && !model.needsConsent && snapshot.verdict != .doNotProceed && !stopped
        if stopped {
            InstrumentHero(art: .stop, eyebrow: "Safety stop", title: "Stop testing",
                           detail: "Disconnect the charger. Have a qualified technician inspect the phone before proceeding.",
                           compact: layout.compactLandscape)
        } else if snapshot.verdict == .doNotProceed {
            InstrumentHero(art: .stop, eyebrow: "Purchase blocker", title: "Do not proceed",
                           detail: "Do not pay. Review the confirmed restriction or external result below.",
                           compact: layout.compactLandscape)
        } else if results {
            InstrumentHero(art: .pause, eyebrow: "Partial results", title: buying ? "Pause before payment" : "Your inspection so far",
                           detail: buying ? "Confirm ownership and activation before paying." : "Review what you recorded or continue checking your phone.",
                           compact: layout.compactLandscape)
        } else if canGuide, let next = progress.next {
            if PilotModel.resumePage(for: session) == .firstChecks {
                Button("Back to first checks", systemImage: "chevron.left") { model.page = .firstChecks }
                    .frame(minHeight: 44)
            }
            layout.pair {
                Text(session.scope.rawValue.capitalized + " · Next · " + next.title)
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: layout.wide ? (layout.compactLandscape ? 48 : 56) : nil, alignment: .leading)
                action(progress.recorded == 0 ? "Start guided checks" : "Continue guided checks", compact: layout.compactLandscape) { walkthrough = true }
                    .frame(maxWidth: layout.wide ? (layout.compactLandscape ? 250 : 300) : .infinity)
            }.padding(layout.compactLandscape ? 12 : 14).background(Theme.lilac, in: RoundedRectangle(cornerRadius: Theme.radius))
        } else {
            InstrumentHero(art: .touch, eyebrow: session.scope.rawValue.capitalized + " inspection",
                           title: "Inspection overview", detail: buying ? "Review unresolved items before paying." : "Choose a check to continue.",
                           compact: layout.compactLandscape)
        }
        if session.preflight?.identity == .mismatch {
            InstrumentRow(title: "Identity mismatch", symbol: "exclamationmark.triangle", detail: "Resolve the discrepancy in Settings.", color: .orange).panel()
        }
        if session.preflight?.buying == true && session.preflight?.ownership == .refused {
            InstrumentRow(title: "Seller refused ownership evidence", symbol: "person.crop.circle.badge.exclamationmark", detail: "Pause payment.", color: .orange).panel()
        }
        let showFindingsFirst = results || snapshot.verdict == .doNotProceed ||
            snapshot.attempts.contains { $0.finding != nil || $0.outcome == .warning || $0.outcome == .fail }
        if showFindingsFirst && !stopped && !session.observations.isEmpty {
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
                let tools = InstrumentProgress(session)
                let touch = model.dualDisplay ? "Touch check" : session.records.isEmpty ? "Start touch check" : "Retry touch check"
                VStack(spacing: layout.gap) {
                    layout.checkRow {
                        layout.checkPair {
                            checkTile(layout, "Guided checks", "checklist", progress.summary, Theme.surface) { showGuides = true }
                            checkTile(layout, "Camera", "camera", tools.cameraDetail, Theme.peach) { camera = true }
                        }
                        layout.checkPair {
                            checkTile(layout, "Motion sensors", "gyroscope", session.scope == .full ? "Tilt & rotation" : "Accelerometer", Theme.mint) { motion = true }
                            checkTile(layout, "Biometric check", "faceid", "Face ID or Touch ID", Theme.surface) { biometrics = true }
                        }
                    }
                    layout.checkRow {
                        layout.checkPair {
                            checkTile(layout, "Display colors", "circle.hexagongrid", model.dualDisplay ? "Outer \(session.viewedPatterns(on: .outer))/6 · Inner \(session.viewedPatterns(on: .inner))/6" : "\(session.viewedPatterns) of 6 viewed", Theme.surface) { chooseScreen(.colors) }
                            checkTile(layout, "Battery & device", "battery.75percent", tools.powerDetail, Theme.yellow) { power = true }
                        }
                        layout.checkPair {
                            checkTile(layout, touch, "hand.draw", session.scope == .full ? "Pinch & trace · 90 sec" : "Trace grid · 90 sec", Theme.lilac) { chooseScreen(.touch) }
                            checkTile(layout, "Mic & speaker", "waveform", tools.audioDetail, Theme.peach) { voice = true }
                        }
                    }
                }
                checkTile(layout, "Connectivity", "network", tools.connectionDetail, Theme.mint) { connectivity = true }
                Button("Skip touch check") { chooseScreen(.skip) }.foregroundStyle(Theme.accent).frame(minHeight: 44)
                if results { touchHistory(session) }
            }
        }
        if !showFindingsFirst && !stopped && !session.observations.isEmpty {
            FindingsPanel(report: snapshot)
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
        if layout.wide && (!results || stopped) && !session.records.isEmpty {
            layout.pair {
                CoveragePanel(report: snapshot, compact: layout.compactLandscape)
                touchHistory(session)
            }
        } else {
            CoveragePanel(report: snapshot, compact: layout.compactLandscape)
            if !results || stopped { touchHistory(session) }
        }
        if stopped {
            VStack(alignment: .leading, spacing: 10) {
                Text("What needs attention").font(.headline)
                InstrumentRow(title: session.safetyStop || session.records.last?.stopSource == .buyer || session.observations.last?.attempt.finding == .unsafe ? "Safety concern reported" : "Safety limit reached",
                              symbol: "exclamationmark.triangle.fill", detail: "Active checks are blocked for this session.", color: .red)
                if buying {
                    Divider()
                    InstrumentRow(title: "Ownership and handover", symbol: "person.badge.clock",
                                  detail: "Unverified. Wait to pay until you can confirm both.", color: .orange)
                }
            }.panel()
        }
        VStack(spacing: 8) {
            row("Preview development PDF", "doc.richtext") { pdf = PilotPDF(session: session, at: Date()) }
            Divider()
            row("Review inspection plan", "checklist") { showPlan = true }
            if Handover.available(for: session, report: snapshot) {
                Divider()
                row("Handover guide", "person.2") { handover = true }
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
#endif
