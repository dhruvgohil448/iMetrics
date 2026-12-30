#if DEBUG
import Foundation

/// The opening questions reuse the same evidence and retry history as the full guide.
struct FirstChecks {
    let questions: [Guide]
    let question: Guide?
    let recorded: Int
    let skipped: Int

    init(_ session: Inspection) {
        let ids = session.preflight?.buying == false
            ? ["PH-01", "PH-02", "PH-03"]
            : ["ID-01", "ID-04", "PH-01"]
        let selected = Guide.selected(for: session)
        questions = ids.compactMap { id in selected.first { $0.id == id } }
        var latest = [String: Outcome]()
        for item in session.observations where ids.contains(item.attempt.testID) {
            latest[item.attempt.testID] = item.attempt.outcome
        }
        question = questions.first { latest[$0.id] == nil }
        recorded = latest.count
        skipped = latest.values.filter { $0 == .unverified(.skipped) }.count
    }

    var title: String {
        switch question?.id {
        case "ID-01": "Is this the phone advertised?"
        case "ID-04": "Can the seller show proof of ownership?"
        case "PH-01": "How does the screen look?"
        case "PH-02": "Is the back glass intact?"
        case "PH-03": "Are the edges and corners intact?"
        default: "Try the touchscreen"
        }
    }

    var instruction: String {
        switch question?.id {
        case "ID-01": "Open Settings → General → About. Compare Model Name, Capacity and iOS Version with the listing, then return here."
        case "ID-04": "Ask for the receipt and evidence the seller can transfer this phone. Keep personal details private."
        case "PH-01": "Tilt the phone toward the light. Look for chips, cracks or glass lifting away from the frame."
        default: question?.instruction ?? "Trace every square with your finger. You can pause at any time. A missed square alone doesn’t prove a fault."
        }
    }
}
#endif
