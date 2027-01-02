import Foundation

enum Capability: String, Codable { case present, absent, unknown }
enum Scope: String, Codable { case quick, full }

enum Accessory: String, Codable, Hashable {
    case secondPhone = "Second phone"
    case charger = "Cable and charger"
    case wifi = "Trusted Wi-Fi"
    case bluetooth = "Bluetooth accessory"
    case nfc = "NDEF test tag"
    case pad = "Wireless charging pad"

    static func required(for id: String) -> Accessory? {
        switch id {
        case "AU-02", "AU-03", "NW-05": .secondPhone
        case "BT-07", "BT-08": .charger
        case "NW-01", "NW-02": .wifi
        case "NW-07": .bluetooth
        case "NW-10": .nfc
        case "BT-10": .pad
        default: nil
        }
    }
}

enum Availability: String, Codable {
    case unknownModel, incompatibleOS, missingAccessory, awaitingValidation, confirmedAbsent
}

struct InspectionPlan {
    let scope: Scope
    let selected: [String]
    let omitted: [String]
    let unavailable: [String: Availability]
    let missing: [String: Accessory]

    func reason(for id: String) -> String {
        #if DEBUG && !IMETRICS_MANAGED
        if id == "NW-10" { return "NFC unavailable in this build" }
        #endif
        if let item = missing[id] { return item.rawValue + " needed" }
        switch unavailable[id] {
        case .unknownModel: return "Model unverified"
        case .incompatibleOS: return "OS incompatible"
        case .confirmedAbsent: return "Feature absent"
        case .missingAccessory: return "Accessory needed"
        case .awaitingValidation: return "Awaiting validation"
        case nil: return "Unverified"
        }
    }

    init(scope: Scope, identifier: String, osMajor: Int, hasSecondPhone: Bool,
         cameraControl: Capability = .unknown, accessories: Set<Accessory>? = nil) {
        self.scope = scope
        let profile = Registry.profile(for: identifier)
        var included = [String]()
        var excluded = [String]()
        var reasons = [String: Availability]()
        var needs = [String: Accessory]()
        for test in Catalog.all {
            let id = test.id
            guard test.depth == .quick || (scope == .full && test.depth == .full) else {
                excluded.append(id)
                continue
            }
            included.append(id)
            if let item = Accessory.required(for: id),
               item == .secondPhone ? !hasSecondPhone : accessories?.contains(item) == false {
                needs[id] = item
                reasons[id] = .missingAccessory
                continue
            }
            guard let profile else {
                reasons[id] = .unknownModel
                continue
            }
            if osMajor < profile.minimumOS {
                reasons[id] = .incompatibleOS
            } else if id == "CT-03", cameraControl == .absent, !profile.controls.contains(.cameraControl) {
                reasons[id] = .confirmedAbsent
            } else {
                reasons[id] = .awaitingValidation
            }
        }
        selected = ["PH-09", "BT-11"] + included.filter { !["PH-09", "BT-11"].contains($0) }
        omitted = excluded
        unavailable = reasons
        missing = needs
    }
}

enum BlockReason: String, Codable {
    case denied, interrupted, timedOut, missingInput, offline, skipped, unavailable
}

protocol DiagnosticAdapter {
    associatedtype Observation
    func prepare() async throws
    func execute() async throws -> Observation
    func cleanup() async
}

extension DiagnosticAdapter {
    func collect() async throws -> Observation {
        do {
            try Task.checkCancellation()
            try await prepare()
            try Task.checkCancellation()
            let observation = try await execute()
            try Task.checkCancellation()
            await cleanup()
            return observation
        } catch {
            await cleanup()
            throw error
        }
    }
}

// DS-06 consumes only sampled cell indices. The UIKit adapter must define reachable cells.
struct TouchCoverage {
    let reachable: Set<Int>
    let sampled: Set<Int>
    var gaps: Set<Int> { reachable.subtracting(sampled) }

    func evaluate(interruption: BlockReason? = nil) -> Outcome {
        if let interruption { return .unverified(interruption) }
        guard !reachable.isEmpty, gaps.isEmpty else { return .unverified(.missingInput) }
        return .pass
    }
}
