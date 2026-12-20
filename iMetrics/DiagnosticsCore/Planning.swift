import Foundation

enum Capability: String, Codable { case present, absent, unknown }
enum Control: String { case silentSwitch, action, cameraControl }
enum Scope: String, Codable { case quick, full }

struct ModelProfile {
    let name: String
    let controls: Set<Control>
    let refreshHz: Int
    let telephoto: Bool
    let minimumOS: Int
}

enum Registry {
    static let version = 1
    // Expected controls only, from SRS §5. No regional assumptions or field validation.
    static func profile(for identifier: String) -> ModelProfile? {
        switch identifier {
        case "iPhone15,4", "iPhone15,5":
            return ModelProfile(name: identifier == "iPhone15,4" ? "iPhone 15" : "iPhone 15 Plus",
                                controls: [.silentSwitch], refreshHz: 60, telephoto: false, minimumOS: 17)
        case "iPhone16,1", "iPhone16,2":
            return ModelProfile(name: identifier == "iPhone16,1" ? "iPhone 15 Pro" : "iPhone 15 Pro Max",
                                controls: [.action], refreshHz: 120, telephoto: true, minimumOS: 17)
        case "iPhone17,3", "iPhone17,4":
            return ModelProfile(name: identifier == "iPhone17,3" ? "iPhone 16" : "iPhone 16 Plus",
                                controls: [.action, .cameraControl], refreshHz: 60, telephoto: false, minimumOS: 18)
        default: return nil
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

    init(scope: Scope, identifier: String, osMajor: Int, hasSecondPhone: Bool,
         cameraControl: Capability = .unknown) {
        self.scope = scope
        let profile = Registry.profile(for: identifier)
        var included = [String]()
        var excluded = [String]()
        var reasons = [String: Availability]()
        for test in Catalog.all {
            let id = test.id
            guard test.depth == .quick || (scope == .full && test.depth == .full) else {
                excluded.append(id)
                continue
            }
            included.append(id)
            guard let profile else {
                reasons[id] = .unknownModel
                continue
            }
            if osMajor < profile.minimumOS {
                reasons[id] = .incompatibleOS
            } else if id == "CT-03", cameraControl == .absent, !profile.controls.contains(.cameraControl) {
                reasons[id] = .confirmedAbsent
            } else if ["AU-02", "AU-03", "NW-05"].contains(id), !hasSecondPhone {
                reasons[id] = .missingAccessory
            } else {
                reasons[id] = .awaitingValidation
            }
        }
        selected = ["PH-09", "BT-11"] + included.filter { !["PH-09", "BT-11"].contains($0) }
        omitted = excluded
        unavailable = reasons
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
