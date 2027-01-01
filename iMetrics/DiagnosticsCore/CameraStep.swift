#if DEBUG
import Foundation

enum CameraStep: String, CaseIterable {
    case near, far, front, ultraWide, telephoto

    static func choices(scope: Scope, ultraWide: Bool, telephoto: Bool) -> [CameraStep] {
        var steps: [CameraStep] = [.near, .front]
        if ultraWide { steps.append(.ultraWide) }
        if scope == .full && telephoto { steps.append(.telephoto) }
        return steps
    }

    var review: String {
        switch self {
        case .ultraWide: "Look for fog, spots and unusual corner blur. Some edge distortion is normal."
        case .telephoto: "Check distant detail in good light. Look for blur or spots."
        default: "Check focus, color and clarity."
        }
    }

    var title: String {
        switch self {
        case .near: "Rear · Near"
        case .far: "Rear · Far"
        case .front: "Front"
        case .ultraWide: "Ultra Wide"
        case .telephoto: "Telephoto"
        }
    }

    var instruction: String {
        switch self {
        case .near: "Aim at a nearby object with visible detail. Avoid faces, documents and private information."
        case .far: "Aim at an object across the room. Hold still and let the camera focus."
        case .ultraWide: "Frame a wide, well-lit scene with detail at the edges. Avoid private information."
        case .telephoto: "Hold still and aim at a distant, well-lit object with visible detail. Avoid faces."
        case .front: "Point the screen toward a well-lit object. Keep faces out of the picture."
        }
    }

    var guide: Guide {
        if self == .ultraWide || self == .telephoto {
            return Guide(self == .ultraWide ? "CA-02" : "CA-03", .controls, .buyer, instruction, [
                Guide.Answer(title + " photo looked clear", .unverified(.missingInput)),
                Guide.Answer("Image quality needs review", .warning, .investigate)
            ])
        }
        let front = self == .front
        return Guide(front ? "CA-04" : "CA-01", .controls, .buyer,
                     front ? CameraStep.front.instruction : "Compare fresh near and far photos for focus, color and clarity.", [
            Guide.Answer(front ? "Front photo looked clear" : "Near and far photos looked clear", .unverified(.missingInput)),
            Guide.Answer("Image quality needs review", .warning, .investigate)
        ])
    }
}

extension Guide {
    static let speaker = Guide("AU-01", .controls, .buyer, "Listen for three short tones through the built-in speaker.", [
        Answer("Three clear tones · built-in speaker", .unverified(.missingInput)),
        Answer("Missing or distorted tones · built-in speaker", .warning, .investigate)
    ])

    static let voice = Guide("AU-04", .controls, .buyer, "Record a short phrase and listen for clarity.", [
        Answer("Speech sounded clear · built-in mic and speaker", .unverified(.missingInput)),
        Answer("Speech was unclear · built-in mic and speaker", .warning, .investigate)
    ])

    // Capture observations have their own capture flow and cannot appear as ordinary questions.
    static func recordable(for session: Inspection) -> [Guide] {
        let guides = selected(for: session)
        guard !session.simulator else { return guides }
        let plan = session.plan
        let instruments = [CameraStep.near.guide, CameraStep.front.guide, CameraStep.ultraWide.guide,
                           CameraStep.telephoto.guide, speaker, voice, haptics, wired,
                           ConnectionKind.wifi.guide, ConnectionKind.cellular.guide] +
            AccessoryRead.allCases.filter { $0.included(in: session) }.map(\.guide)
        let charging: [Guide] = session.deviceDetails?.wirelessPad == true ? [.wireless] : []
        return guides + (instruments + charging).filter {
            plan.selected.contains($0.id) && plan.missing[$0.id] == nil
        }
    }
}
#endif
