import Foundation

/// Separate from diagnostic attempts. Recording a buyer observation never verifies a component.
struct BuyerChecklist {
    enum Answer: String {
        case observed = "Observed"
        case concern = "Needs review"
        case skipped = "Not checked"
    }

    static let before = [
        Handover.Step("ID-01", "Compare the listing", "Settings → General → About. Match model, capacity and iOS. Keep serial numbers private."),
        Handover.Step("ID-04", "Check ownership evidence", "Check the receipt and seller’s right to transfer. Keep details private."),
        Handover.Step("PH-01", "Inspect the glass and frame", "Check for cracks, dents and gaps in bright light. Stop if glass lifts."),
        Handover.Step("DS-06", "Try touch and display", "Draw across Notes with permission. Look for gaps or spots. Retest any missed areas."),
        Handover.Step("CA-01", "Try the cameras", "Focus near and far. Switch cameras. Avoid faces and documents."),
        Handover.Step("AU-04", "Listen to a recording", "Ask the owner to record and play a voice memo. Listen for gaps or distortion. Let them delete it."),
        Handover.Step("BT-02", "Review battery health", "Settings → Battery → Battery Health. Check capacity and service alerts.")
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
    var followUp: String? {
        if stopped { return "Stop charging and testing. Seek qualified service." }
        if answers["HO-03"] == .concern { return "Stop the purchase. Resolve the activation issue with the owner before paying." }
        if answers["HO-04"] == .concern { return "Pause payment. Resolve unexpected management with the organization first." }
        if answers["ID-04"] == .concern { return "Pause payment until the seller can establish ownership and permission to transfer." }
        if answers["ID-01"] == .concern { return "Resolve the listing discrepancy before paying." }
        return nil
    }

    enum Filter: String, CaseIterable {
        case all = "All"
        case concerns = "Concerns"
        case unchecked = "Not checked"
    }

    var nextUnanswered: Int? {
        guard !stopped else { return nil }
        return steps.firstIndex { answers[$0.id] == nil }
    }

    // A skip is an explicit choice. Offer another look only from review.
    var reviewTarget: Int? {
        guard followUp == nil else { return nil }
        return nextUnanswered ?? steps.firstIndex { answers[$0.id] == .skipped }
    }

    func items(_ filter: Filter) -> [Handover.Step] {
        steps.filter { step in
            switch filter {
            case .all: return true
            case .concerns: return answers[step.id] == .concern
            case .unchecked: return answers[step.id] == nil || answers[step.id] == .skipped
            }
        }
    }

    func status(for step: Handover.Step) -> String {
        guard let answer = answers[step.id] else { return "Unanswered" }
        return answer == .skipped ? "Skipped" : answer.rawValue
    }

    var summary: String {
        let concerns = items(.concerns).count
        let unchecked = items(.unchecked).count
        return "\(concerns) to review · \(unchecked) not checked"
    }

    // Instructions only. Neither sharing nor opening the guide verifies a transfer.
    var beforeResetGuide: [Handover.Step] {
        guard !handover, !stopped, steps.allSatisfy({ answers[$0.id] == .observed }) else { return [] }
        return Handover.before
    }

    static let resetReminder = "Save these notes and open the copy on another device before any reset. After reset, start a separate checklist and confirm it is the same phone."

    var export: String {
        var lines = ["iMetrics · \(title) · Manual buyer notes", "No automated checks. Hardware, ownership and handover remain unverified."]
        if stopped { lines.append("STOP · Safety concern reported.") }
        if let followUp { lines.append(followUp) }
        lines.append(summary)
        for step in steps {
            lines.append("\(step.id) · \(step.title) · \(status(for: step))")
        }
        if !beforeResetGuide.isEmpty {
            lines.append("Before reset · Guidance only")
            lines.append(Self.resetReminder)
            for item in beforeResetGuide { lines.append(item.title + " · " + item.instruction) }
        }
        return lines.joined(separator: "\n")
    }
}
