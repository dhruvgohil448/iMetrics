import Foundation

/// Separate from diagnostic attempts. Recording a buyer observation never verifies a component.
struct BuyerChecklist {
    enum Answer: String {
        case observed = "Observed"
        case concern = "Needs review"
        case skipped = "Not checked"
    }

    static let before = [
        Handover.Step("ID-01", "Compare the listing", "Compare Model Name, Capacity and iOS Version in Settings → General → About with the listing. Leave serial numbers private."),
        Handover.Step("ID-04", "Check ownership evidence", "Ask for the receipt and proof the seller can transfer the phone. Keep personal details private."),
        Handover.Step("PH-01", "Inspect the glass and frame", "Look for cracks, dents and uneven seams in bright light. Stop if the glass is lifting."),
        Handover.Step("DS-06", "Try touch and display", "With permission, draw across the screen in Notes. Look for gaps, lines or spots. A missed area alone cannot confirm a fault."),
        Handover.Step("CA-01", "Try the cameras", "Use Camera to focus on a nearby object, then a distant one. Switch cameras. Avoid faces and private documents."),
        Handover.Step("AU-04", "Listen to a recording", "Ask the owner to record a short phrase in Voice Memos and play it back. Listen for missing words or distortion. Let the owner remove the clip."),
        Handover.Step("BT-02", "Review battery health", "Ask the owner to open Settings → Battery → Battery Health. Check maximum capacity and any service messages.")
    ]
    let handover: Bool
    var steps: [Handover.Step] { handover ? Handover.after : Self.before }
    private(set) var answers: [String: Answer] = [:]
    private(set) var stopped = false

    mutating func record(_ answer: Answer, for id: String) {
        guard !stopped, steps.contains(where: { $0.id == id }) else { return }
        answers[id] = answer
    }

    mutating func stop() { stopped = true }

    var title: String { handover ? "After reset" : "Before purchase" }
    var summary: String {
        let concerns = answers.values.filter { $0 == .concern }.count
        let unchecked = steps.filter { answers[$0.id] == nil || answers[$0.id] == .skipped }.count
        return "\(concerns) to review · \(unchecked) not checked"
    }

    var export: String {
        var lines = ["iMetrics · \(title) · Manual buyer notes", "No automated checks. Hardware, ownership and handover remain unverified."]
        if stopped { lines.append("STOP · Safety concern reported.") }
        lines.append(summary)
        for step in steps {
            lines.append("\(step.id) · \(step.title) · \((answers[step.id] ?? .skipped).rawValue)")
        }
        return lines.joined(separator: "\n")
    }
}
