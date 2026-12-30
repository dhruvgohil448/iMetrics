import Foundation

/// A manual record travels with the buyer. It never contributes diagnostic attempts.
enum Handover {
    struct Step: Identifiable {
        let id: String
        let title: String
        let instruction: String

        init(_ id: String, _ title: String, _ instruction: String) {
            self.id = id
            self.title = title
            self.instruction = instruction
        }
    }

    static let before = [
        Step("HO-01", "Seller release",
             "Confirm ownership and permission to transfer. After backing up, the seller signs out and turns off Find My privately. Never share credentials."),
        Step("HO-02", "Backup and consent",
             "Open the exported copy on another device first. Confirm the seller has a backup and agrees to erase. Only the seller initiates any erase in Settings.")
    ]
    static let after = [
        Step("HO-03", "Online activation",
             "Observe setup while online. Stop the purchase if Activation Lock appears or the previous owner’s Apple Account is required."),
        Step("HO-04", "Remote Management",
             "Pause payment if setup shows unexpected organization enrollment or Remote Management. Resolve it with the organization first."),
        Step("BI-03", "Buyer unlock",
             "After transfer, the buyer privately enrolls Face ID or Touch ID, locks and unlocks the phone and repeats the biometric check where supported."),
        Step("HO-05", "Confirm the phone and retest",
             "Independently compare the phone with the original device. Repeat calls, data, Wi-Fi, touch, display, camera and charging checks."),
        Step("HO-06", "Transaction record",
             "Confirm disclosed condition, price, receipt, return window and handover. Keep paperwork private. Leave unresolved items open.")
    ]

    #if DEBUG
    static func available(for session: Inspection, report: ReportSnapshot) -> Bool {
        guard let preflight = session.preflight else { return false }
        return preflight.buying && session.consent?.version == 1 && !session.stopped &&
            report.sessionID == session.id && report.verdict != .stop && report.verdict != .doNotProceed &&
            preflight.ownership != .refused && preflight.identity != .mismatch
    }
    #endif
}
