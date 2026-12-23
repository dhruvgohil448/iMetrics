#if DEBUG
import Foundation

enum CameraStep: String, CaseIterable {
    case near, far, front

    var title: String {
        switch self {
        case .near: "Rear · Near"
        case .far: "Rear · Far"
        case .front: "Front"
        }
    }

    var instruction: String {
        switch self {
        case .near: "Aim at a nearby object with visible detail. Avoid faces, documents and private information."
        case .far: "Aim at an object across the room. Hold still and let the camera focus."
        case .front: "Point the screen toward a well-lit object. Keep faces out of the picture."
        }
    }

    var guide: Guide {
        let front = self == .front
        return Guide(front ? "CA-04" : "CA-01", .controls, .buyer,
                     front ? CameraStep.front.instruction : "Compare fresh near and far photos for focus, color and clarity.", [
            Guide.Answer(front ? "Front photo looked clear" : "Near and far photos looked clear", .unverified(.missingInput)),
            Guide.Answer("Image quality needs review", .warning, .investigate)
        ])
    }
}

extension Guide {
    static let voice = Guide("AU-04", .controls, .buyer, "Record a short phrase and listen for clarity.", [
        Answer("Speech sounded clear · built-in mic and speaker", .unverified(.missingInput)),
        Answer("Speech was unclear · built-in mic and speaker", .warning, .investigate)
    ])

    // Capture observations have their own capture flow and cannot appear as ordinary questions.
    static func recordable(for session: Inspection) -> [Guide] {
        let guides = selected(for: session)
        guard !session.simulator else { return guides }
        let ids = session.plan.selected
        return guides + [CameraStep.near.guide, CameraStep.front.guide, voice].filter { ids.contains($0.id) }
    }
}
#endif
