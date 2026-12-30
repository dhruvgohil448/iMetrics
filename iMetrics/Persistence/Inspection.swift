#if DEBUG
import Foundation

struct PinchObservation: Codable, Equatable {
    var peak = 0
    var releasedPinch = false

    var summary: String {
        "Peak contacts: \(peak) · " + (releasedPinch ? "Pinch and release observed" : "Pinch and release unconfirmed")
    }
}

struct TouchRecord: Codable, Identifiable {
    let id: UUID
    let started: Date
    let finished: Date
    let durationMS: Int?
    let cells: Set<Int>
    let reason: BlockReason?
    let unsafe: Bool
    var protocolVersion: Int?
    var retryOf: UUID?
    var sessionID: UUID?
    var appBuild: String?
    var stopSource: Source?
    var screen: InspectionScreen?
    var pinch: PinchObservation?

    var summary: String {
        let status: String
        switch reason {
        case .interrupted: status = "Interrupted"
        case .timedOut: status = "Timed out"
        case .skipped: status = "Skipped by user"
        case .unavailable: status = "Safety stop"
        default: status = cells.count == 112 ? "Grid covered" : "Incomplete grid"
        }
        return (screen?.prefix ?? "") + "\(status) · \(cells.count)/112 cells · Unverified"
            + (pinch.map { " · " + $0.summary } ?? "")
    }

    var attempt: Attempt {
        // The pilot measures coverage only. No validated hardware outcome exists.
        Attempt(id: id, testID: "DS-06", observedAt: finished, source: stopSource ?? .app,
                outcome: .unverified(reason ?? .unavailable), finding: unsafe ? .unsafe : nil)
    }
}

struct Inspection: Codable, Identifiable {
    let id: UUID
    let created: Date
    let scope: Scope
    let secondPhone: Bool
    let model: String
    let os: String
    let build: String
    let simulator: Bool
    var pending: Date?
    var records: [TouchRecord] = []
    var safetyStop = false
    var safetyDate: Date?
    var name: String?
    var consent: Consent?
    var preflight: Preflight?
    var deviceDetails: DeviceDetails?
    var guided: [GuidedRecord]?
    var patterns: [DisplayObservation]?
    var pendingPattern: Pattern?
    var pendingScreen: InspectionScreen?
    var thermalStopAt: Date?

    var title: String { name ?? "\(scope.rawValue.capitalized) inspection" }
    var modelLabel: String { Registry.profile(for: model)?.name ?? (simulator ? "Simulator" : "Unconfirmed model") }
    var stopped: Bool { thermalStopAt != nil || safetyStop || records.contains { $0.unsafe } || observations.contains { $0.attempt.finding == .unsafe } }

    var plan: InspectionPlan {
        InspectionPlan(scope: scope, identifier: model, osMajor: Int(os.split(separator: ".").first ?? "") ?? 0,
                       hasSecondPhone: secondPhone, accessories: deviceDetails?.accessories)
    }

    func snapshot(at date: Date) -> ReportSnapshot {
        var attempts = records.map(\.attempt)
        if safetyStop {
            attempts.append(Attempt(id: id, testID: "PH-09", observedAt: safetyDate ?? created, source: .buyer,
                                    outcome: .warning, finding: .unsafe))
        }
        if let preflight {
            attempts += preflight.concerns(at: created)
        }
        attempts += observations.map(\.attempt)
        attempts += displayHistory.map(\.attempt)
        if let date = thermalStopAt {
            attempts.append(Attempt(id: id, testID: "BT-11", observedAt: date, source: .app,
                                    outcome: .warning, finding: .unsafe))
        }
        return RiskEngine.evaluate(sessionID: id, plan: plan, attempts: attempts,
                                   handoverConfirmed: false, at: date)
    }

    // Hints only. A new attempt must collect every cell again.
    func retryGaps(for screen: InspectionScreen?) -> Set<Int> {
        guard let last = records.last(where: { $0.screen == screen && !$0.cells.isEmpty }),
              last.protocolVersion == 1, !last.unsafe else { return [] }
        return TouchGrid.cells.subtracting(last.cells)
    }

    mutating func finish(cells: Set<Int>, reason: BlockReason?, durationMS: Int?, at date: Date, source: Source = .app, pinch: PinchObservation? = nil) {
        guard let start = pending else { return }
        let previous = records.last(where: { $0.screen == pendingScreen })?.id
        records.append(TouchRecord(id: UUID(), started: start, finished: date, durationMS: durationMS,
                                   cells: cells, reason: reason, unsafe: reason == .unavailable,
                                   protocolVersion: 1, retryOf: previous, sessionID: id,
                                   appBuild: build, stopSource: reason == .unavailable ? source : nil, screen: pendingScreen, pinch: scope == .full ? pinch : nil))
        pendingScreen = nil
        pending = nil
    }
}

#endif
