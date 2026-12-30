#if DEBUG
import Foundation

enum ReviewChecklist: String {
    case buttons = "CT-01"
    case calls = "NW-05"

    enum Response: String, CaseIterable {
        case unchecked = "Not checked"
        case observed = "Observed"
        case concern = "Needs review"
    }

    func fields(for model: String) -> [String] {
        if self == .calls { return ["Outgoing call", "Incoming call", "Sent SMS", "Received SMS"] }
        var keys = ["Side", "Volume up", "Volume down"]
        if Registry.profile(for: model)?.controls.contains(.home) == true { keys.append("Home") }
        return keys
    }

    func summary(for model: String, selections: [String: Response]) -> String {
        fields(for: model).map { key in
            key + " – " + (selections[key] ?? .unchecked).rawValue
        }.joined(separator: " · ")
    }

    // Accept only the canonical field labels for this device, including on reload.
    func answer(_ text: String, model: String) -> Guide.Answer? {
        let keys = fields(for: model)
        let parts = text.components(separatedBy: " · ")
        guard parts.count == keys.count else { return nil }
        var selections: [String: Response] = [:]
        for (key, part) in zip(keys, parts) {
            guard let value = Response.allCases.first(where: { part == key + " – " + $0.rawValue }) else { return nil }
            selections[key] = value
        }
        guard selections.values.contains(where: { $0 != .unchecked }) else { return nil }
        if selections.values.contains(.concern) { return Guide.Answer(text, .warning, .investigate) }
        return Guide.Answer(text, .unverified(.missingInput))
    }
}
#endif
