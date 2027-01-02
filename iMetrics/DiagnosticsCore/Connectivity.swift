#if DEBUG
import Foundation

enum ConnectionKind: String, CaseIterable, Identifiable {
    case wifi = "Wi-Fi"
    case cellular = "Cellular"
    var id: String { self == .wifi ? "NW-01" : "NW-03" }

    static func next(in session: Inspection) -> Self {
        let recorded = Set(session.observations.map { $0.attempt.testID })
        let plan = session.plan
        let available = allCases.filter { plan.missing[$0.id] == nil }
        return available.first { !recorded.contains($0.id) } ?? available.first ?? .cellular
    }

    var guide: Guide {
        Guide(id, .system, .app, "Check the active route. A network path alone cannot confirm internet access.",
              ConnectionEvidence.allCases.map { $0.response(for: self) })
    }
}

enum RouteObservation: Equatable {
    case waiting, unavailable, ambiguous, active(ConnectionKind)

    init(satisfied: Bool, wifi: Bool, cellular: Bool) {
        guard satisfied else { self = .unavailable; return }
        guard wifi != cellular else { self = .ambiguous; return }
        self = .active(wifi ? .wifi : .cellular)
    }

    var description: String {
        switch self {
        case .waiting: "Checking the current route…"
        case .unavailable: "No usable route reported"
        case .ambiguous: "Couldn’t isolate Wi-Fi or cellular"
        case .active(let kind): "Current route · " + kind.rawValue
        }
    }
}

enum ConnectionEvidence: CaseIterable {
    case routeOnly, response, inconclusive, timeout, unknown

    func answer(for kind: ConnectionKind, route: RouteObservation) -> Guide.Answer {
        (route == .active(kind) ? self : .unknown).response(for: kind)
    }

    fileprivate func response(for kind: ConnectionKind) -> Guide.Answer {
        let prefix = kind.rawValue + " route observed · "
        switch self {
        case .routeOnly: return Guide.Answer(prefix + "internet untested", .unverified(.missingInput))
        case .response: return Guide.Answer(prefix + "HTTPS 204 received", .unverified(.unavailable))
        case .inconclusive: return Guide.Answer(prefix + "HTTPS inconclusive", .unverified(.offline))
        case .timeout: return Guide.Answer(prefix + "HTTPS timed out", .unverified(.timedOut))
        case .unknown: return Guide.Answer(kind.rawValue + " route unconfirmed", .unverified(.unavailable))
        }
    }
}
enum AccessoryRead: String, CaseIterable {
    case bluetooth = "NW-07"
    case nfc = "NW-10"

    // Preserve historical NFC records even when this build cannot start a scan.
    static var supported: [Self] {
        #if IMETRICS_MANAGED
        return allCases
        #else
        return [.bluetooth]
        #endif
    }

    var label: String {
        self == .bluetooth ? "BLE battery data received" : "NDEF message received"
    }

    var guide: Guide {
        Guide(rawValue, .system, .app, "Read a known test accessory.",
              [Guide.Answer(label, .unverified(.missingInput))])
    }

    // Historical records remain valid after a later stop. Active checks enforce consent and safety separately.
    func included(in inspection: Inspection) -> Bool {
        guard inspection.scope == .full, !inspection.simulator,
              let details = inspection.deviceDetails else { return false }
        return self == .bluetooth ? details.bluetooth : details.nfcTag == true
    }

    static func validBattery(_ data: Data?) -> Bool {
        guard let data, data.count == 1, let percent = data.first else { return false }
        return percent <= 100
    }
}
#endif
