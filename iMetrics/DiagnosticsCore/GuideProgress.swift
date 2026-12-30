#if DEBUG
import Foundation

/// Navigation progress only. A response or a skip never implies a diagnostic pass.
struct GuideProgress {
    let total: Int
    let recorded: Int
    let skipped: Int
    let next: Guide?
    var remaining: Int { total - recorded }

    init(_ session: Inspection) {
        let selected = Self.questions(for: session)
        var latest: [String: GuidedRecord] = [:]
        for record in session.observations { latest[record.attempt.testID] = record }
        total = selected.count
        recorded = selected.filter { latest[$0.id] != nil }.count
        skipped = selected.filter { latest[$0.id]?.attempt.outcome == .unverified(.skipped) }.count
        next = selected.first { latest[$0.id] == nil }
    }

    // Keep the original catalog available to validate previously saved answers.
    static func questions(for session: Inspection) -> [Guide] {
        let selected = Guide.selected(for: session)
        guard session.preflight?.buying == false else { return selected }
        return selected.filter { $0.group != .identity }
    }

    var summary: String {
        "\(recorded) of \(total) recorded" + (skipped > 0 ? " · \(skipped) skipped" : "")
    }
}
#endif
