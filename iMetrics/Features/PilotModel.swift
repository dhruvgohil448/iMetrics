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
        let inspection = Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: secondPhone,
                                    model: model, os: UIDevice.current.systemVersion,
                                    build: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown",
                                    simulator: simulator, safetyStop: unsafe,
                                    consent: consent, preflight: preflight)
        commit(inspection, page: unsafe ? .results : .overview)
    }

    func newInspection() {
        guard session == nil else { return }
        secondPhone = false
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
        next.safetyStop = true
        next.safetyDate = Date()
        commit(next, page: .results)
    }

    func prepare(skip: Bool) {
        guard var next = session, !needsConsent, sameEnvironment, !busy, !running, next.pending == nil,
              next.snapshot(at: Date()).verdict != .stop else { return }
        cells = []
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
