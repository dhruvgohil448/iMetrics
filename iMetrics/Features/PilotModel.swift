#if DEBUG
import SwiftUI

@MainActor
final class PilotModel: ObservableObject {
    enum Page { case home, consent, safety, overview, results }
    @Published var page = Page.home
    enum Tab { case home, inspect, reports }
    @Published var tab = Tab.home
    @Published private(set) var library = InspectionLibrary()
    var session: Inspection? { library.active }
    @Published var details = DeviceDetails()
    @Published var preflight = Preflight()
    private var consent: Consent?
    private var generation = 0
    var needsConsent: Bool { session?.consent?.version != 1 }

    static var device: (simulator: Bool, model: String) {
        #if targetEnvironment(simulator)
        return (true, "Simulator")
        #else
        var system = utsname()
        guard uname(&system) == 0 else { return (false, "Unknown") }
        return (false, withUnsafeBytes(of: system.machine) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
        })
        #endif
    }
    var sameEnvironment: Bool {
        guard let session else { return true }
        let device = Self.device
        return device.simulator == session.simulator && device.model == session.model &&
            session.os == UIDevice.current.systemVersion &&
            session.build == (Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown")
    }
    @Published var busy = true
    @Published var error: String?
    @Published var running = false
    @Published var cells = Set<Int>()
    @Published var seconds = 90
    @Published var scope = Scope.quick
    @Published var secondPhone = false
    private let store: InspectionStore
    private var timer: Task<Void, Never>?
    private var start: ContinuousClock.Instant?
    private var retry: (() -> Void)?
    private var active = true

    init(store: InspectionStore = InspectionStore()) {
        #if targetEnvironment(simulator)
        if let key = ProcessInfo.processInfo.environment["IMETRICS_UI_TEST"], let id = UUID(uuidString: key) {
            self.store = InspectionStore(url: URL.temporaryDirectory.appending(path: id.uuidString))
            return
        }
        #endif
        self.store = store
    }

    @Published var screen: InspectionScreen?
    var dualDisplay: Bool {
        #if targetEnvironment(simulator)
        let id = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
        #else
        let id = Self.device.model
        #endif
        return Registry.profile(for: id)?.dualDisplay == true
    }

    var hot: Bool {
        [.serious, .critical].contains(ProcessInfo.processInfo.thermalState)
    }

    func load() async {
        busy = true
        do {
            library = try await store.load()
            error = nil
        } catch {
            self.error = "The inspection could not be read. Unlock the phone and retry."
            retry = { [weak self] in Task { await self?.load() } }
        }
        busy = false
    }

    func retrySave() {
        error = nil
        retry?()
    }

    private func commit(_ next: Inspection?, page: Page, launch: Bool = false) {
        var library = self.library
        library.active = next
        persist(library, page: page, launch: launch)
    }

    private func persist(_ next: InspectionLibrary, page: Page, launch: Bool = false) {
        guard !busy else { return }
        let token = generation
        busy = true
        Task { [self] in
            do {
                try await store.save(next)
                library = next
                self.page = page
                if page == .home && tab == .inspect { tab = .home }
                retry = nil
                busy = false
                if launch {
                    if active && token == generation && !hot { beginCapture() }
                    else { finish(hot ? .unavailable : .interrupted) }
                }
            } catch {
                busy = false
                tab = .home
                self.page = .home
                self.error = "Could not save changes. Check available storage and retry."
                // A failed start must never launch capture later from an error screen.
                var recovery = next
                if launch {
                    recovery.active?.finish(cells: [], reason: .interrupted, durationMS: nil, at: Date())
                }
                retry = { [weak self] in self?.persist(recovery, page: .home) }
            }
        }
    }

    func grantConsent() {
        let consent = Consent(version: 1, granted: Date())
        if var next = session {
            next.consent = consent
            commit(next, page: .overview)
        } else {
            self.consent = consent
            page = .safety
        }
    }

    func create(unsafe: Bool) {
        guard session == nil, let consent else { return }
        let (simulator, model) = Self.device
        if !preflight.buying { details.askingPrice = nil }
        if !details.discrepancies(identifier: model).isEmpty {
            preflight.identity = .mismatch
        }
        let inspection = Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: secondPhone,
                                    model: model, os: UIDevice.current.systemVersion,
                                    build: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown",
                                    simulator: simulator, safetyStop: unsafe,
                                    consent: consent, preflight: preflight, deviceDetails: details)
        commit(inspection, page: unsafe ? .results : .overview)
    }

    func newInspection() {
        guard session == nil else { return }
        screen = nil
        secondPhone = false
        details = DeviceDetails()
        preflight = Preflight()
        consent = nil
        tab = .inspect
        page = .consent
    }

    func rename(_ name: String) {
        guard var next = session, let clean = Self.validName(name) else { return }
        next.name = clean
        commit(next, page: page)
    }

    static func validName(_ text: String) -> String? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...40).contains(value.count),
              value.allSatisfy({ $0.isLetter || $0 == " " || $0 == "-" }),
              value.contains(where: { $0.isLetter }) else { return nil }
        return value
    }

    func archive() {
        var next = library
        next.archive(at: Date())
        persist(next, page: .home)
    }

    func deleteArchive(_ id: UUID) {
        var next = library
        next.history.removeAll { $0.id == id }
        persist(next, page: .home)
    }

    func deleteAll() { persist(InspectionLibrary(), page: .home) }
    func delete() { commit(nil, page: .home) }

    func stopBeforeCapture() {
        guard var next = session, !running else { return }
        interruptPattern(&next)
        next.safetyStop = true
        next.safetyDate = Date()
        commit(next, page: .results)
    }

    func stopForThermalState() {
        guard hot, !busy, !running, var next = session, !next.stopped else { return }
        interruptPattern(&next)
        next.thermalStopAt = Date()
        commit(next, page: .results)
    }

    private func interruptPattern(_ session: inout Inspection) {
        if let pattern = session.pendingPattern {
            _ = session.recordPattern(pattern, response: .interrupted, at: Date())
        }
    }

    func beginPattern(_ pattern: Pattern) async -> Bool {
        guard !running, !busy, active, sameEnvironment, !needsConsent,
              var next = session, !next.stopped, next.pending == nil, next.pendingPattern == nil else { return false }
        guard !hot else { stopForThermalState(); return false }
        let token = generation
        guard !dualDisplay || screen != nil else { return false }
        next.pendingScreen = dualDisplay ? screen : nil
        next.pendingPattern = pattern
        var updated = library
        updated.active = next
        busy = true
        do {
            try await store.save(updated)
            library = updated
            busy = false
        } catch {
            busy = false
            tab = .home
            page = .home
            self.error = "Cannot start the pattern until the inspection is saved."
            retry = { [weak self] in Task { await self?.load() } }
            return false
        }
        guard active, generation == token, !Task.isCancelled, !hot else {
            savePattern(pattern, response: .interrupted)
            return false
        }
        return true
    }

    func savePattern(_ pattern: Pattern, response: DisplayObservation.Response) {
        guard !running, !busy, sameEnvironment, var next = session else { return }
        guard !hot else { stopForThermalState(); return }
        guard next.recordPattern(pattern, response: response, at: Date()) else { return }
        commit(next, page: .results)
    }

    func saveObservation(_ id: String, answer: String? = nil, value: Int? = nil, guided: Bool = false) -> Bool {
        guard !busy, !running, active, sameEnvironment, var next = session,
              next.record(id, answer: answer, value: value, at: Date()) else { return false }
        let keepGoing = guided && next.observations.last?.attempt.finding == nil &&
            next.snapshot(at: Date()).verdict != .doNotProceed && GuideProgress(next).next != nil
        commit(next, page: keepGoing ? .overview : .results)
        return true
    }

    func prepare(skip: Bool) {
        guard var next = session, !needsConsent, sameEnvironment, !busy, !running, next.pending == nil, next.pendingPattern == nil,
              next.snapshot(at: Date()).verdict != .stop else { return }
        cells = []
        guard !dualDisplay || screen != nil else { return }
        next.pendingScreen = dualDisplay ? screen : nil
        next.pending = Date()
        if skip || hot {
            next.finish(cells: [], reason: hot ? .unavailable : .skipped, durationMS: 0, at: Date())
            commit(next, page: .results)
        } else {
            commit(next, page: .overview, launch: true)
        }
    }

    private func beginCapture() {
        start = .now
        seconds = 90
        running = true
        timer = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                guard let self, let start = self.start else { return }
                seconds = max(0, 90 - Int(start.duration(to: .now).components.seconds))
                if hot { finish(.unavailable) }
                else if seconds == 0 { finish(.timedOut) }
            }
        }
    }

    func sample(_ visited: Set<Int>) {
        guard running, let start else { return }
        if hot { finish(.unavailable); return }
        if start.duration(to: .now) >= .seconds(90) { finish(.timedOut); return }
        cells = visited
        if TouchCoverage(reachable: TouchGrid.cells, sampled: visited).evaluate() == .pass {
            finish(nil)
        }
    }

    func sceneChanged(_ phase: ScenePhase) {
        active = phase == .active
        if !active { generation += 1 }
        if !active && running { finish(.interrupted) }
    }

    func finish(_ reason: BlockReason?, source: Source = .app) {
        guard var next = session, next.pending != nil, !busy else { return }
        timer?.cancel()
        running = false
        let ms = start.map { Int($0.duration(to: .now) / .milliseconds(1)) }
        start = nil
        next.finish(cells: cells, reason: reason, durationMS: ms, at: Date(), source: source)
        commit(next, page: .results)
    }
}
#endif
