#if DEBUG
// Only recorded responses affect navigation. No hardware outcome is inferred.
struct InstrumentProgress {
    private let latest: [String: Outcome]
    let wireless: Bool
    private let charger: Bool
    private let wifi: Bool
    private let accessories: [AccessoryRead]

    init(_ session: Inspection) {
        var responses: [String: Outcome] = [:]
        for item in session.observations {
            responses[item.attempt.testID] = item.attempt.outcome
        }
        latest = responses
        let plan = session.plan
        wireless = session.scope == .full && session.deviceDetails?.wirelessPad == true
        charger = plan.missing["BT-07"] == nil
        accessories = AccessoryRead.supported.filter { $0.included(in: session) }
        wifi = plan.missing["NW-01"] == nil
    }

    func nextLens(in available: [CameraStep]) -> CameraStep {
        let choices = available.filter { $0 != .far }
        return choices.first { latest[$0.guide.id] == nil } ?? choices.first ?? .near
    }

    var suggestSpeaker: Bool { latest["AU-04"] != nil && latest["AU-01"] == nil }

    var cameraDetail: String {
        summary(["CA-01", "CA-02", "CA-03", "CA-04"], initial: "Choose a lens")
    }

    var audioDetail: String {
        if suggestSpeaker { return "Next · Speaker" }
        if latest["AU-01"] != nil && latest["AU-04"] == nil { return "Next · Microphone" }
        return summary(["AU-01", "AU-04"], initial: "Record & listen")
    }

    var suggestCharging: Bool { charger && latest["CT-04"] != nil && latest["BT-07"] == nil }

    var suggestWireless: Bool {
        wireless && !suggestCharging && latest["CT-04"] != nil && latest["BT-10"] == nil
    }

    var powerDetail: String {
        if suggestCharging { return "Next · Charging" }
        if suggestWireless { return "Next · Wireless charging" }
        return summary(["BT-07", "BT-10", "CT-04"], initial: "Charging & haptics")
    }

    var connectionDetail: String {
        if latest["NW-01"] != nil && latest["NW-03"] == nil { return "Next · Cellular" }
        if wifi && latest["NW-03"] != nil && latest["NW-01"] == nil { return "Next · Wi-Fi" }
        if latest["NW-03"] != nil, let next = accessories.first(where: { latest[$0.rawValue] == nil }) {
            return next == .bluetooth ? "Next · Bluetooth" : "Next · NFC"
        }
        return summary(["NW-01", "NW-03"] + accessories.map(\.rawValue),
                       initial: accessories.isEmpty ? "Wi-Fi & cellular" : "Network & accessories")
    }

    private func summary(_ ids: [String], initial: String) -> String {
        let answers = ids.compactMap { latest[$0] }
        guard !answers.isEmpty else { return initial }
        let skips = answers.filter { $0 == .unverified(.skipped) }.count
        if skips == 0 { return "\(answers.count) recorded" }
        if skips == answers.count { return "\(skips) skipped" }
        return "\(answers.count - skips) recorded · \(skips) skipped"
    }
}
#endif
