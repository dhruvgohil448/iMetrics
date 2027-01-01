#if DEBUG
import Foundation

enum GuideGroup: String, CaseIterable {
    case identity = "Identity & ownership"
    case exterior = "Physical condition"
    case battery = "Battery in Settings"
    case controls = "Display & controls"
    case system = "System & connectivity"
}

struct Guide: Identifiable {
    struct Answer {
        let label: String
        let outcome: Outcome
        let finding: Finding?
        init(_ label: String, _ outcome: Outcome, _ finding: Finding? = nil) {
            self.label = label
            self.outcome = outcome
            self.finding = finding
        }
    }

    let id: String
    let group: GuideGroup
    let source: Source
    let instruction: String
    let answers: [Answer]
    let range: ClosedRange<Int>?
    let link: URL?
    var title: String { Catalog.all.first { $0.id == id }?.name ?? id }

    init(_ id: String, _ group: GuideGroup, _ source: Source, _ instruction: String,
         _ answers: [Answer], range: ClosedRange<Int>? = nil, link: String? = nil) {
        self.id = id
        self.group = group
        self.source = source
        self.instruction = instruction
        self.range = range
        self.link = link.flatMap(URL.init(string:))
        self.answers = answers + [
            Answer("Could not verify", .unverified(.missingInput)),
            Answer("Skip for now", .unverified(.skipped))
        ]
    }

    func response(to label: String, model: String) -> Answer? {
        if let choice = answers.first(where: { $0.label == label }) { return choice }
        return ReviewChecklist(rawValue: id)?.answer(label, model: model)
    }

    static let haptics = Guide("CT-04", .controls, .buyer, "Hold the phone and feel for two taps.", [
        Answer("Felt two taps without rattling", .unverified(.missingInput)),
        Answer("No vibration or unusual rattling", .warning, .investigate)
    ])

    static let wireless = Guide("BT-10", .battery, .buyer, "Disconnect all cables. Start with the phone off a compatible powered pad.", [
        Answer("Placed on pad and saw charging or full", .unverified(.missingInput))
    ])

    static let wired = Guide("BT-07", .battery, .buyer, "Connect a known-good cable and charger with wireless power removed.", [
        Answer("Connected cable and saw charging or full", .unverified(.missingInput))
    ])

    static let all: [Guide] = {
        let compare: [Answer] = [
            Answer("All details match", .pass),
            Answer("Mismatch", .warning, .investigate)
        ]
        let physical: [Answer] = [
            Answer("No visible issue", .pass),
            Answer("Cosmetic wear", .warning, .adverse),
            Answer("Damage needs review", .warning, .investigate),
            Answer("Suspected safety hazard", .warning, .unsafe)
        ]
        return [
            Guide("ID-01", .identity, .settings, "Compare the model, capacity and iOS version in Settings → General → About with the seller’s claim. A match only establishes consistency.", compare),
            Guide("ID-02", .identity, .settings, "Compare the serial number in About with the invoice or box. Do not copy the number here. Leave unverified if there is no comparison document.", compare),
            Guide("ID-03", .identity, .settings, "Compare each IMEI in About with the corresponding invoice or box entry. Never enter identifiers in this app.", compare),
            Guide("ID-04", .identity, .buyer, "Inspect the receipt and evidence of lawful transfer for this phone. A verbal claim alone is insufficient. Keep all paperwork private.", [
                Answer("Matching receipt and transfer evidence", .pass),
                Answer("Inconsistent documents", .warning, .investigate),
                Answer("Seller declined", .unverified(.denied), .investigate)
            ]),
            Guide("ID-05", .identity, .external, "With permission, check Apple coverage now. Record only the status shown. Coverage cannot establish ownership or originality.", [
                Answer("Coverage active", .pass), Answer("Coverage expired", .warning, .adverse),
                Answer("Lookup unavailable", .unverified(.offline))
            ], link: "https://checkcoverage.apple.com/"),
            Guide("ID-06", .identity, .external, "India only. With consent, use Sanchar Saathi’s official IMEI check for every applicable identifier. Record today’s result. A clear lookup is time-limited.", [
                Answer("All lookups clear", .pass), Answer("Confirmed blocked, lost or stolen", .fail, .confirmedBlocker),
                Answer("Details differ", .warning, .investigate), Answer("Lookup unavailable", .unverified(.offline))
            ], link: "https://sancharsaathi.gov.in/"),
            Guide("ID-07", .identity, .settings, "In Settings → General → About, check Parts and Service History. Record the most concerning entry. A missing section does not establish originality.", [
                Answer("Section absent", .unverified(.missingInput)),
                Answer("Genuine", .warning, .adverse), Answer("Used", .warning, .adverse),
                Answer("Unknown", .warning, .investigate), Answer("Finish Repair", .warning, .investigate)
            ]),
            Guide("ID-08", .identity, .settings, "Compare Carrier Lock in About with the carrier you need. Only choose incompatible if the displayed restriction rules out your carrier.", [
                Answer("No SIM restrictions", .pass), Answer("Restriction compatible with my carrier", .pass),
                Answer("Confirmed incompatible", .fail, .confirmedBlocker)
            ]),
            Guide("ID-09", .identity, .settings, "Check Settings → General → VPN & Device Management for unexpected profiles or supervision. Repeat during setup after handover.", [
                Answer("No unexpected profile shown", .pass), Answer("Unexpected profile", .warning, .investigate)
            ]),
            Guide("ID-10", .identity, .seller, "Ask about repairs and past liquid or impact damage. These answers stay separate from independent evidence.", [
                Answer("Seller reports repairs", .unverified(.missingInput), .adverse),
                Answer("Seller reports no repairs", .unverified(.missingInput))
            ]),
            Guide("PH-01", .exterior, .buyer, "Tilt the front glass in bright light. Look for scratches, chips, cracks or lifting.", physical),
            Guide("PH-02", .exterior, .buyer, "With permission, remove the case and check the back, corners and camera surround.", physical),
            Guide("PH-03", .exterior, .buyer, "Inspect the frame for dents, bending and uneven seams. Do not flex the device.", physical),
            Guide("PH-04", .exterior, .buyer, "Look along the display edge without pressing or prying. Stop for lifting or separation.", [
                Answer("Seated evenly", .pass), Answer("Visible residue", .warning, .investigate),
                Answer("Lifted or separating", .warning, .unsafe)
            ]),
            Guide("PH-05", .exterior, .buyer, "Visually check the exposed screws by the port. Tool marks alone do not establish a repair.", [
                Answer("No visible issue", .pass), Answer("Marks or missing screws", .warning, .investigate)
            ]),
            Guide("PH-06", .exterior, .buyer, "Check the camera glass for scratches, chips, fog or dust. This does not test image quality.", physical),
            Guide("PH-07", .exterior, .buyer, "Look at the port and any SIM tray without inserting tools. Stop for corrosion or possible liquid damage.", [
                Answer("No visible issue", .pass), Answer("Bent or damaged", .warning, .investigate),
                Answer("Possible liquid damage", .warning, .unsafe)
            ]),
            Guide("PH-08", .exterior, .buyer, "Only check an accessible indicator when you know its location for this model. Do not open the phone. A normal appearance cannot rule out liquid ingress.", [
                Answer("No red indication visible", .unverified(.missingInput)), Answer("Red indication", .warning, .unsafe)
            ]),
            Guide("BT-02", .battery, .settings, "In Settings → Battery → Battery Health, read Maximum Capacity. Use the displayed percentage, not current charge.", [], range: 0...100),
            Guide("BT-03", .battery, .settings, "Read Cycle Count in Battery Health or About if shown. Do not substitute zero for an unavailable value.", [], range: 0...999999),
            Guide("BT-05", .battery, .settings, "Check Battery Health and Parts and Service History for a battery alert. Record the displayed status.", [
                Answer("No alert shown in Battery Health", .pass), Answer("Service", .warning, .investigate),
                Answer("Unknown part", .warning, .investigate), Answer("Unable to verify", .warning, .investigate),
                Answer("Finish Repair", .warning, .investigate)
            ]),
            Guide("DS-02", .controls, .buyer, "Open Display colors and inspect gray and white. Look for keyboard or status bar ghosts, flicker and uneven tint. Return here to record what you saw.", [
                Answer("No visible ghosting or uneven tint", .unverified(.missingInput)),
                Answer("Ghosting, flicker or uneven tint", .warning, .investigate)
            ]),
            Guide("DS-03", .controls, .buyer, "With permission, open Control Center and note the brightness. Move from low to moderately bright, then restore the original level. Watch for flicker or sudden jumps.", [
                Answer("Brightness changed smoothly and was restored", .unverified(.missingInput)),
                Answer("Flicker, jumps or no response", .warning, .investigate)
            ]),
            Guide("DS-08", .controls, .buyer, "In Touch, trace across, down and diagonally. Try repeated taps. Scroll the inspection plan and type a few test letters in search, then clear them. Look for extra or missing touches.", [
                Answer("Dragging, taps, scrolling and typing felt consistent", .unverified(.missingInput)),
                Answer("Unexpected touches or repeated dropouts", .warning, .investigate)
            ]),
            Guide("DS-04", .controls, .settings, "With permission, open Settings → Display & Brightness. Note the original True Tone setting, toggle it, observe the screen and restore it. A missing control deserves review. Its presence cannot prove originality.", [
                Answer("Change observed and setting restored", .unverified(.unavailable)),
                Answer("No clear change", .unverified(.missingInput)),
                Answer("Setting missing", .warning, .investigate)
            ]),
            Guide("CT-01", .controls, .buyer, "Ask the owner to lock and wake the phone, then unlock it privately. Try each volume button and restore the volume. Test Home if present. Press one button at a time.", []),
            Guide("CT-02", .controls, .buyer, "With permission, note the original state. For a Ring/Silent switch, toggle it and restore it. For an Action button, ask the owner to demonstrate a safe configured action. Skip if the action is unknown or sensitive.", [
                Answer("Expected response observed", .unverified(.unavailable)),
                Answer("No clear response", .unverified(.missingInput)),
                Answer("Inconsistent behavior", .warning, .investigate)
            ]),
            Guide("CT-03", .controls, .buyer, "On an equipped phone, ask the owner to open Camera with Camera Control. Check light press, swipe and capture with a non-private subject. Have the owner remove the test photo and restore any changes.", [
                Answer("All actions observed", .unverified(.unavailable)),
                Answer("Could not complete every action", .unverified(.missingInput)),
                Answer("Inconsistent behavior", .warning, .investigate)
            ]),
            Guide("AU-02", .system, .buyer, "With permission, call a consenting second phone. Use the earpiece at normal volume, with Bluetooth and speakerphone off. Check that both people understand each other. Do not record the call.", [
                Answer("Both people heard clear speech", .unverified(.missingInput)),
                Answer("Unclear or missing speech", .warning, .investigate)
            ]),
            Guide("SN-05", .system, .buyer, "During a consenting earpiece call, cover the top sensor, then uncover it. Watch for the screen to turn off and back on. Do not record the call.", [
                Answer("Screen turned off and back on", .unverified(.missingInput)),
                Answer("Screen repeatedly failed to respond", .warning, .investigate)
            ]),
            Guide("AU-03", .system, .buyer, "During a consenting call in a private place, switch to speakerphone. Check speech in both directions, then switch back. Do not record the call.", [
                Answer("Clear both ways on a cellular call", .unverified(.missingInput)),
                Answer("Clear both ways on a Wi-Fi call", .unverified(.missingInput)),
                Answer("Unclear speech on a cellular call", .warning, .investigate),
                Answer("Unclear speech on a Wi-Fi call", .warning, .investigate)
            ]),
            Guide("NW-04", .system, .buyer, "Confirm the regional model and SIM or eSIM support with your carrier. Do not activate a paid plan.", [
                Answer("Carrier confirmed compatibility", .pass), Answer("Incompatible or uncertain", .warning, .investigate)
            ]),
            Guide("NW-05", .system, .buyer, "With both owners’ permission, use a second phone to call each way and exchange a harmless test SMS each way. Charges may apply. Leave SMS unchecked if you used iMessage, RCS or an unknown service. Return here to record outcomes only.", []),
            Guide("ST-05", .system, .buyer, "The owner can check Analytics Data in Privacy & Security for repeated recent panic-full entries. Do not copy logs. Missing entries after reset are inconclusive.", [
                Answer("Repeated recent entries", .warning, .investigate), Answer("No clear evidence", .unverified(.missingInput))
            ])
        ]
    }()

    static func selected(for session: Inspection) -> [Guide] {
        let plan = session.plan
        let ids = Set(plan.selected)
        let profile = Registry.profile(for: session.model)
        return all.filter { guide in
            guard ids.contains(guide.id), plan.missing[guide.id] == nil else { return false }
            if ["AU-02", "AU-03", "SN-05", "NW-05"].contains(guide.id) {
                return session.secondPhone && !session.simulator
            }
            guard guide.group == .controls else { return true }
            guard !session.simulator, let profile,
                  let major = Int(session.os.split(separator: ".").first ?? ""), major >= profile.minimumOS else { return false }
            if guide.id == "CT-02" { return !profile.controls.isDisjoint(with: [.action, .silentSwitch]) }
            return guide.id != "CT-03" || profile.controls.contains(.cameraControl)
        }
    }
}

extension Source {
    var displayName: String {
        switch self {
        case .app: "App observation"
        case .buyer: "Buyer observation"
        case .settings: "Settings observation"
        case .external: "External result entered by buyer"
        case .seller: "Seller statement"
        }
    }
}

struct GuidedRecord: Codable, Identifiable {
    let sessionID: UUID
    let attempt: Attempt
    let answer: String
    let value: Int?
    let version: Int
    let retryOf: UUID?
    var id: UUID { attempt.id }

    var description: String {
        if let value { return attempt.testID == "BT-02" ? "\(value)% maximum capacity" : "\(value) cycles" }
        return answer
    }
}

extension Inspection {
    var observations: [GuidedRecord] { guided ?? [] }

    mutating func record(_ id: String, answer: String? = nil, value: Int? = nil, at date: Date) -> Bool {
        guard !stopped, consent?.version == 1, pending == nil, pendingPattern == nil,
              let guide = Guide.recordable(for: self).first(where: { $0.id == id }) else { return false }
        let response: Guide.Answer
        if let value {
            guard guide.range?.contains(value) == true, answer == nil else { return false }
            // Reading a number verifies only that the Settings value was observed.
            response = Guide.Answer("Value observed", .pass)
        } else {
            guard let answer, let choice = guide.response(to: answer, model: model) else { return false }
            response = choice
        }
        let attempt = Attempt(id: UUID(), testID: id, observedAt: date, source: guide.source,
                              outcome: response.outcome, finding: response.finding)
        let previous = observations.last { $0.attempt.testID == id }?.id
        if guided == nil { guided = [] }
        let entry = GuidedRecord(sessionID: self.id, attempt: attempt, answer: response.label,
                                 value: value, version: 1, retryOf: previous)
        guided?.append(entry)
        return true
    }
}
#endif
