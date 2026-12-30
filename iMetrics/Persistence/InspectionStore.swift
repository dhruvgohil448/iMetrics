#if DEBUG
import Foundation

struct Consent: Codable {
    let version: Int
    let granted: Date
}

struct Preflight: Codable {
    enum Identity: String, Codable, CaseIterable {
        case unknown = "Not checked"
        case consistent = "Appears consistent"
        case mismatch = "Mismatch"
    }
    enum Ownership: String, Codable, CaseIterable {
        case unknown = "Not checked"
        case presented = "Evidence presented"
        case refused = "Seller refused"
    }
    var buying = true
    var identity = Identity.unknown
    var ownership = Ownership.unknown

    // A preliminary answer cannot clear a mandatory check.
    func concerns(at date: Date) -> [Attempt] {
        var attempts = [Attempt]()
        if identity == .mismatch {
            attempts.append(Attempt(id: identityID, testID: "ID-01", observedAt: date, source: .buyer,
                                    outcome: .warning, finding: .investigate))
        }
        if buying && ownership == .refused {
            attempts.append(Attempt(id: ownershipID, testID: "ID-04", observedAt: date, source: .buyer,
                                    outcome: .unverified(.denied), finding: .investigate))
        }
        return attempts
    }
    private var identityID = UUID()
    private var ownershipID = UUID()
}

struct ArchivedInspection: Codable, Identifiable {
    let session: Inspection
    let report: ReportSnapshot
    var id: UUID { session.id }
}

struct InspectionLibrary: Codable {
    var version = 2
    var active: Inspection?
    var history: [ArchivedInspection] = []

    mutating func archive(at date: Date) {
        guard let active, active.pending == nil, active.pendingPattern == nil else { return }
        history.insert(ArchivedInspection(session: active, report: active.snapshot(at: date)), at: 0)
        self.active = nil
    }

    func validate() throws {
        guard version == 2 else { throw CocoaError(.fileReadUnsupportedScheme) }
        let sessions = history.map(\.session) + [active].compactMap { $0 }
        guard Set(sessions.map(\.id)).count == sessions.count,
              history.allSatisfy({ $0.session.pending == nil && $0.session.pendingPattern == nil && $0.report.sessionID == $0.id }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        for session in sessions {
            if session.pendingPattern != nil && (session.pending != nil || session.stopped || session.consent?.version != 1) {
                throw CocoaError(.fileReadCorruptFile)
            }
            var seen = Set<UUID>()
            var previous: [String: UUID] = [:]
            let allowed = Guide.recordable(for: session)
            for entry in session.observations {
                let id = entry.attempt.testID
                guard entry.sessionID == session.id, entry.version == 1,
                      let guide = allowed.first(where: { $0.id == id }),
                      guide.source == entry.attempt.source,
                      entry.retryOf == previous[id], seen.insert(entry.id).inserted else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                if let number = entry.value {
                    guard guide.range?.contains(number) == true, entry.attempt.outcome == .pass,
                          entry.attempt.finding == nil else { throw CocoaError(.fileReadCorruptFile) }
                } else {
                    guard let choice = guide.response(to: entry.answer, model: session.model),
                          choice.outcome == entry.attempt.outcome, choice.finding == entry.attempt.finding
                    else { throw CocoaError(.fileReadCorruptFile) }
                }
                previous[id] = entry.id
            }
            if session.pendingScreen != nil && session.pending == nil && session.pendingPattern == nil {
                throw CocoaError(.fileReadCorruptFile)
            }
            var previousColor: [InspectionScreen?: [Pattern: UUID]] = [:]
            for entry in session.displayHistory {
                guard entry.protocolVersion == 1, entry.sessionID == session.id,
                      entry.retryOf == previousColor[entry.screen, default: [:]][entry.pattern], seen.insert(entry.id).inserted else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                previousColor[entry.screen, default: [:]][entry.pattern] = entry.id
            }
            var previousTouch: [InspectionScreen?: UUID] = [:]
            for record in session.records {
                if let pinch = record.pinch {
                    guard session.scope == .full, record.reason != .skipped,
                          pinch.peak >= 0, !pinch.releasedPinch || pinch.peak >= 2 else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                }
                guard record.cells.isSubset(of: TouchGrid.cells),
                      record.sessionID == nil || record.sessionID == session.id,
                      record.retryOf == nil || record.retryOf == previousTouch[record.screen],
                      seen.insert(record.id).inserted else { throw CocoaError(.fileReadCorruptFile) }
                previousTouch[record.screen] = record.id
            }
        }
    }
}

actor InspectionStore {
    // Keep the original path so an atomic replacement also completes the v1 migration.
    let url: URL
    init(url: URL = URL.applicationSupportDirectory.appending(path: "pilot-v1.json")) {
        self.url = url
    }

    func save(_ library: InspectionLibrary) throws {
        try library.validate()
        let files = FileManager.default
        if library.active == nil && library.history.isEmpty {
            do { try files.removeItem(at: url) }
            catch CocoaError.fileNoSuchFile { return }
            return
        }
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(library).write(to: url, options: [.atomic, .completeFileProtection])
    }

    private struct Header: Decodable { let version: Int? }

    func load() throws -> InspectionLibrary {
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch CocoaError.fileReadNoSuchFile { return InspectionLibrary() }
        let decoder = JSONDecoder()
        let version = try decoder.decode(Header.self, from: data).version
        var library: InspectionLibrary
        switch version {
        case nil: library = InspectionLibrary(active: try decoder.decode(Inspection.self, from: data))
        case 2: library = try decoder.decode(InspectionLibrary.self, from: data)
        default: throw CocoaError(.fileReadUnsupportedScheme)
        }
        try library.validate()
        let interrupted = library.active?.pending != nil
        if interrupted {
            library.active?.finish(cells: [], reason: .interrupted, durationMS: nil, at: Date())
        }
        let color = library.active?.pendingPattern
        if let color {
            guard library.active?.recordPattern(color, response: .interrupted, at: Date()) == true else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        if interrupted || color != nil || version == nil { try save(library) }
        return library
    }
}
#endif
