import Foundation

enum Source: String, Codable { case app, buyer, settings, external, seller }
enum Outcome: Equatable, Codable {
    case pass, fail, warning, unverified(BlockReason), notApplicable
}
enum Finding: String, Codable {
    case unsafe, confirmedBlocker, investigate, adverse
}
struct Attempt: Codable {
    let id: UUID
    let testID: String
    let observedAt: Date
    let source: Source
    let outcome: Outcome
    let finding: Finding?
}

enum Verdict: Int, Codable {
    case stop, doNotProceed, pause, review, noIssueInTestedScope
}

struct Concern: Codable {
    let testID: String
    let verdict: Verdict
    let reason: String
    let nextAction: String
    let sources: [Source]
}

struct ReportSnapshot: Codable {
    let id: UUID
    let sessionID: UUID
    let generatedAt: Date
    let policyVersion: Int
    let catalogVersion: Int
    let registryVersion: Int
    let scope: Scope
    let handoverConfirmed: Bool
    let attempts: [Attempt]
    let omitted: [String]
    let outcomes: [String: Outcome]
    let concerns: [Concern]
    let planReasons: [String: String]?

    func planReason(_ id: String) -> String {
        planReasons?[id] ?? "No recorded reason"
    }

    var verdict: Verdict {
        concerns.map(\.verdict).min { $0.rawValue < $1.rawValue } ?? .noIssueInTestedScope
    }
    var eligible: Int { outcomes.values.filter { $0 != .notApplicable }.count }
    var tested: Int {
        outcomes.values.filter {
            switch $0 {
            case .pass, .fail, .warning: return true
            default: return false
            }
        }.count
    }
}

// Internal policy projection only. M0 has no report export or production result writer.
enum RiskEngine {
    static let critical: Set<String> = [
        "ID-01", "ID-02", "ID-03", "ID-04", "ID-06", "ID-07", "ID-08", "ID-09",
        "PH-09", "DS-01", "DS-06", "DS-08", "CA-01", "CA-04", "AU-02", "AU-04",
        "BI-02", "NW-03", "NW-04", "NW-05", "BT-05", "BT-07",
        "HO-01", "HO-02", "HO-03", "HO-04", "HO-05"
    ]

    static func accepts(_ source: Source, for test: TestDefinition) -> Bool {
        switch test.mode {
        case .automated: return source == .app
        case .external: return source == .external
        case .guided: return source == .buyer
        case .manual: return source == .buyer || source == .settings
        }
    }

    static func evaluate(sessionID: UUID, plan: InspectionPlan, attempts: [Attempt],
                         handoverConfirmed: Bool, at date: Date) -> ReportSnapshot {
        let grouped = Dictionary(grouping: attempts, by: \.testID)
        var outcomes = [String: Outcome]()
        var concerns = [Concern]()
        for test in Catalog.all where plan.selected.contains(test.id) || critical.contains(test.id) {
            let id = test.id
            let history = grouped[id] ?? []
            func flag(_ verdict: Verdict, _ reason: String, _ action: String) {
                concerns.append(Concern(testID: id, verdict: verdict, reason: reason,
                                        nextAction: action, sources: history.map(\.source)))
            }
            let valid = history.filter { attempt in
                if accepts(attempt.source, for: test) { return true }
                // A route reading cannot verify cellular transfer. Buyer call notes
                // cannot establish external success, but preserve skips and concerns.
                if id == "NW-03", attempt.source == .app, case .unverified = attempt.outcome { return true }
                if ["AU-02", "AU-03", "NW-05"].contains(id), attempt.source == .buyer {
                    if case .unverified = attempt.outcome { return true }
                    return attempt.outcome == .warning && attempt.finding == .investigate
                }
                return false
            }
            if history.contains(where: { $0.finding == .unsafe }) ||
                (["PH-09", "BT-11"].contains(id) && history.contains { $0.outcome == .fail }) {
                flag(.stop, "Unsafe condition suspected", "Stop testing and charging. Seek service.")
            }
            if valid.contains(where: { $0.finding == .confirmedBlocker ||
                ($0.outcome == .fail && ["ID-06", "ID-08", "HO-03", "HO-04", "DS-06", "BI-02"].contains(id)) }) {
                flag(.doNotProceed, "Confirmed purchase blocker", "Do not proceed with payment.")
            }
            if history.contains(where: { $0.finding == .investigate }) {
                flag(.pause, "Unresolved finding", "Obtain independent evidence before payment.")
            }
            if history.contains(where: { $0.finding == .adverse }) {
                flag(.review, "Adverse finding", "Review condition and repair costs.")
            }
            if plan.unavailable[id] == .confirmedAbsent && history.isEmpty {
                outcomes[id] = .notApplicable
                continue
            }
            let measured = valid.map(\.outcome).filter { [.pass, .fail, .warning].contains($0) }
            let conflict = measured.contains { $0 != measured.first }
            let result: Outcome
            if conflict {
                result = .unverified(.missingInput)
                flag(.pause, "Conflicting attempts", "Compare evidence and repeat under known conditions.")
            } else if let last = valid.last, last.outcome != .notApplicable {
                result = last.outcome
            } else {
                result = .unverified(.missingInput)
            }
            outcomes[id] = result
            if result != .pass {
                flag(critical.contains(id) ? .pause : .review, "Unresolved check",
                     "Verify \(test.name) with the required evidence.")
            }
            if id == "HO-05" && !handoverConfirmed {
                flag(.pause, "Handover incomplete", "Confirm setup and post-reset checks before payment.")
            }
        }
        return ReportSnapshot(id: UUID(), sessionID: sessionID, generatedAt: date, policyVersion: 1,
                              catalogVersion: Catalog.version, registryVersion: Registry.version,
                              scope: plan.scope, handoverConfirmed: handoverConfirmed, attempts: attempts,
                              omitted: plan.omitted, outcomes: outcomes, concerns: concerns,
                              planReasons: Dictionary(uniqueKeysWithValues: plan.selected.map { ($0, plan.reason(for: $0)) }))
    }
}
