#if DEBUG
import Foundation

// Explicit user selection. A window size cannot identify a physical panel.
enum InspectionScreen: String, Codable, CaseIterable {
    case outer = "Outer", inner = "Inner"
    var prefix: String { rawValue + " (user selected) · " }
}

enum Pattern: String, CaseIterable, Codable, Identifiable {
    case white, gray, black, red, green, blue
    var id: String { rawValue }
}

struct DisplayObservation: Codable, Identifiable {
    enum Response: String, Codable, CaseIterable {
        case clear = "No issue seen"
        case lines = "Lines or flicker"
        case pixels = "Pixel or spot"
        case tint = "Tint or patches"
        case skipped = "Skipped"
        case interrupted = "Interrupted"
        case timedOut = "Timed out"

        var outcome: Outcome {
            switch self {
            case .clear: .unverified(.unavailable)
            case .lines, .pixels, .tint: .warning
            case .skipped: .unverified(.skipped)
            case .interrupted: .unverified(.interrupted)
            case .timedOut: .unverified(.timedOut)
            }
        }
    }
    let id: UUID
    let sessionID: UUID
    let retryOf: UUID?
    let pattern: Pattern
    let observedAt: Date
    let response: Response
    let protocolVersion: Int

    var screen: InspectionScreen?
    var summary: String { (screen?.prefix ?? "") + pattern.rawValue.capitalized + " · " + response.rawValue }
    var attempt: Attempt {
        Attempt(id: id, testID: "DS-01", observedAt: observedAt, source: .buyer,
                outcome: response.outcome, finding: response.outcome == .warning ? .investigate : nil)
    }
}

extension Inspection {
    var displayHistory: [DisplayObservation] { patterns ?? [] }
    var viewedPatterns: Int { viewedPatterns(on: nil) }
    func viewedPatterns(on screen: InspectionScreen?) -> Int {
        Set(displayHistory.filter { $0.screen == screen && ($0.response == .clear || $0.response.outcome == .warning) }.map(\.pattern)).count
    }
    mutating func recordPattern(_ pattern: Pattern, response: DisplayObservation.Response, at date: Date) -> Bool {
        guard !stopped, pending == nil, pendingPattern == pattern, consent?.version == 1 else { return false }
        pendingPattern = nil
        let previous = displayHistory.last { $0.pattern == pattern && $0.screen == pendingScreen }
        let entry = DisplayObservation(id: UUID(), sessionID: id, retryOf: previous?.id, pattern: pattern,
                                       observedAt: date, response: response, protocolVersion: 1, screen: pendingScreen)
        pendingScreen = nil
        if patterns == nil { patterns = [] }
        patterns?.append(entry)
        return true
    }
}
#endif
