import Foundation

/// One optional local draft per purchase stage. Never persist consent or infer device identity on resume.
struct ChecklistDraftStore {
    private struct Draft: Codable {
        let version: Int
        let handover: Bool
        let answers: [String: String]
        let stopped: Bool
    }

    private let directory: URL
    private func file(_ handover: Bool) -> URL {
        directory.appendingPathComponent(handover ? "after.json" : "before.json")
    }

    // Move the original single draft only after validating its embedded stage.
    func migrateLegacyDraft() throws {
        let legacy = directory.appendingPathComponent("notes.json")
        guard let notes = try read(legacy) else { return }
        try FileManager.default.moveItem(at: legacy, to: file(notes.handover))
    }

    func discardLegacyDraft() throws {
        try FileManager.default.removeItem(at: directory.appendingPathComponent("notes.json"))
    }

    init(root: URL = URL.applicationSupportDirectory) {
        var folder = root.appendingPathComponent("BuyerDraft", isDirectory: true)
        #if targetEnvironment(simulator)
        if let key = ProcessInfo.processInfo.environment["IMETRICS_UI_TEST"], let id = UUID(uuidString: key) {
            folder.appendPathComponent(id.uuidString, isDirectory: true)
        }
        #endif
        directory = folder
    }

    func save(_ notes: BuyerChecklist) throws {
        let draft = Draft(version: 1, handover: notes.handover,
                          answers: notes.answers.mapValues(\.rawValue), stopped: notes.stopped)
        var folder = directory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try folder.setResourceValues(flags)
        try JSONEncoder().encode(draft).write(to: file(notes.handover), options: [.atomic, .completeFileProtection])
    }

    func load(handover: Bool) throws -> BuyerChecklist? {
        guard let notes = try read(file(handover)) else { return nil }
        guard notes.handover == handover else { throw CocoaError(.fileReadCorruptFile) }
        return notes
    }

    private func read(_ file: URL) throws -> BuyerChecklist? {
        let data: Data
        do { data = try Data(contentsOf: file) }
        catch CocoaError.fileReadNoSuchFile { return nil }
        let draft = try JSONDecoder().decode(Draft.self, from: data)
        guard draft.version == 1 else { throw CocoaError(.fileReadUnknown) }
        var notes = BuyerChecklist(handover: draft.handover)
        for (id, value) in draft.answers {
            guard let answer = BuyerChecklist.Answer(rawValue: value),
                  notes.steps.contains(where: { $0.id == id }) else { throw CocoaError(.fileReadCorruptFile) }
            notes.record(answer, for: id)
        }
        if draft.stopped { notes.stop() }
        return notes
    }

    func clear(handover: Bool) throws {
        do { try FileManager.default.removeItem(at: file(handover)) }
        catch CocoaError.fileNoSuchFile { return }
    }
}
