import XCTest
@testable import iMetrics

final class FoundationTests: XCTestCase {
    func testDraftRoundTripAndDeletion() throws {
        let root = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ChecklistDraftStore(root: root)
        for after in [true, false] {
            XCTAssertNil(try store.load(handover: after))
            var notes = BuyerChecklist(handover: after)
            notes.record(.skipped, for: notes.steps[0].id)
            notes.record(.concern, for: notes.steps[1].id)
            try store.save(notes)
            XCTAssertEqual(try store.load(handover: after)?.export, notes.export)
            notes.stop()
            try store.save(notes)
            var restored = try XCTUnwrap(store.load(handover: after))
            restored.record(.observed, for: notes.steps[0].id)
            XCTAssertEqual(restored.export, notes.export)
            XCTAssertNil(restored.reviewTarget)
            try store.clear(handover: after)
            try store.clear(handover: after)
            XCTAssertNil(try store.load(handover: after))
        }
    }

    func testStageDraftsMigrateAndDeleteIndependently() throws {
        let root = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ChecklistDraftStore(root: root)
        var before = BuyerChecklist(handover: false)
        before.record(.concern, for: "ID-01")
        var after = BuyerChecklist(handover: true)
        after.record(.skipped, for: "HO-03")
        after.stop()
        try store.save(after)
        let folder = root.appendingPathComponent("BuyerDraft")
        try FileManager.default.moveItem(at: folder.appendingPathComponent("after.json"),
                                         to: folder.appendingPathComponent("notes.json"))
        try store.migrateLegacyDraft()
        try store.migrateLegacyDraft()
        try store.save(before)
        XCTAssertEqual(try store.load(handover: false)?.export, before.export)
        XCTAssertEqual(try store.load(handover: true)?.export, after.export)
        try store.clear(handover: false)
        XCTAssertNil(try store.load(handover: false))
        XCTAssertEqual(try store.load(handover: true)?.export, after.export)
        try store.clear(handover: true)
        XCTAssertNil(try store.load(handover: true))
    }

    func testDraftRejectsMixedStages() throws {
        let root = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ChecklistDraftStore(root: root)
        try store.save(BuyerChecklist(handover: false))
        let file = root.appendingPathComponent("BuyerDraft/notes.json")
        let invalid = #"{"version":1,"handover":false,"answers":{"HO-03":"Observed"},"stopped":false}"#
        try Data(invalid.utf8).write(to: file)
        XCTAssertThrowsError(try store.migrateLegacyDraft())
        XCTAssertEqual(try Data(contentsOf: file), Data(invalid.utf8))
    }

    func testResetGuideRequiresCompleteUnflaggedPurchaseNotes() {
        for handover in [false, true] {
            var notes = BuyerChecklist(handover: handover)
            XCTAssertTrue(notes.beforeResetGuide.isEmpty)
            for step in notes.steps { notes.record(.observed, for: step.id) }
            XCTAssertEqual(notes.beforeResetGuide.map(\.id), handover ? [] : ["HO-01", "HO-02"])
            XCTAssertEqual(notes.export.contains("Before reset · Guidance only"), !handover)
            for answer in [BuyerChecklist.Answer.concern, .skipped] {
                notes.record(answer, for: notes.steps[2].id)
                XCTAssertTrue(notes.beforeResetGuide.isEmpty)
                XCTAssertFalse(notes.export.contains("Seller release"))
            }
            notes.record(.observed, for: notes.steps[2].id)
            notes.stop()
            XCTAssertTrue(notes.beforeResetGuide.isEmpty)
        }
    }

    func testReviewPrioritizesUnansweredThenOffersOptionalSkips() {
        for handover in [false, true] {
            var notes = BuyerChecklist(handover: handover)
            let steps = notes.steps
            notes.record(.skipped, for: steps[0].id)
            XCTAssertEqual(notes.reviewTarget, 1)
            for step in steps.dropFirst() { notes.record(.observed, for: step.id) }
            XCTAssertNil(notes.nextUnanswered)
            XCTAssertEqual(notes.reviewTarget, 0)
            notes.record(.observed, for: steps[0].id)
            XCTAssertNil(notes.reviewTarget)
            notes.record(.skipped, for: steps[1].id)
            notes.record(.concern, for: steps[0].id)
            XCTAssertNil(notes.reviewTarget)
            notes.record(.observed, for: steps[0].id)
            XCTAssertEqual(notes.reviewTarget, 1)
            notes.stop()
            XCTAssertNil(notes.reviewTarget)
        }
    }

    func testChecklistFiltersKeepSkipsSeparateFromRemainingSteps() {
        var notes = BuyerChecklist(handover: false)
        notes.record(.skipped, for: "ID-01")
        notes.record(.concern, for: "ID-04")
        XCTAssertEqual(notes.nextUnanswered, 2)
        XCTAssertTrue(notes.export.contains("Compare the listing · Skipped"))
        XCTAssertTrue(notes.export.contains("Inspect the glass and frame · Unanswered"))
        XCTAssertEqual(notes.items(.concerns).map(\.id), ["ID-04"])
        XCTAssertEqual(notes.items(.unchecked).count, 6)
        XCTAssertEqual(notes.items(.all).count, 7)
        notes.record(.observed, for: "ID-04")
        XCTAssertNil(notes.followUp)
        XCTAssertTrue(notes.items(.concerns).isEmpty)
        XCTAssertEqual(notes.answers["ID-01"], .skipped)
        notes.stop()
        XCTAssertNil(notes.nextUnanswered)
    }

    func testManualNotesStaySeparateAndSafetyLocksAnswers() {
        var notes = BuyerChecklist(handover: false)
        notes.record(.observed, for: "HO-03")
        XCTAssertTrue(notes.answers.isEmpty)
        notes.record(.concern, for: "ID-01")
        notes.record(.skipped, for: "ID-04")
        XCTAssertEqual(notes.summary, "1 to review · 6 not checked")
        notes.stop()
        notes.record(.observed, for: "ID-01")
        XCTAssertTrue(notes.export.contains("STOP"))
        XCTAssertTrue(notes.export.contains("Needs review"))
        XCTAssertFalse(notes.export.contains("HO-03"))
        let handover = BuyerChecklist(handover: true)
        XCTAssertTrue(handover.export.contains("HO-03"))
        XCTAssertFalse(handover.export.contains("ID-01"))
        XCTAssertTrue(handover.export.contains("unverified"))
    }

    func testManualCriticalConcernsSurviveExportAndYieldToSafety() {
        for id in ["ID-01", "ID-04", "HO-03", "HO-04"] {
            var notes = BuyerChecklist(handover: id.hasPrefix("HO"))
            notes.record(.concern, for: id)
            XCTAssertNotNil(notes.followUp)
            XCTAssertTrue(notes.export.contains(notes.followUp ?? "missing warning"))
            notes.stop()
            XCTAssertTrue(notes.followUp?.contains("Stop charging") == true)
        }
    }

    let now = Date(timeIntervalSince1970: 100)
    let plan = InspectionPlan(scope: .quick, identifier: "iPhone15,4", osMajor: 17, hasSecondPhone: true)

    func attempt(_ id: String, _ result: Outcome, _ source: Source = .buyer,
                 _ finding: Finding? = nil) -> Attempt {
        Attempt(id: UUID(), testID: id, observedAt: now, source: source, outcome: result, finding: finding)
    }

    // Synthetic evidence is confined to this test bundle.
    var complete: [Attempt] {
        Catalog.all.filter { $0.depth == .quick }.map {
            attempt($0.id, .pass, $0.mode == .automated ? .app : $0.mode == .external ? .external : .buyer)
        }
    }

    func report(_ attempts: [Attempt], handover: Bool = true) -> ReportSnapshot {
        RiskEngine.evaluate(sessionID: UUID(), plan: plan, attempts: attempts,
                            handoverConfirmed: handover, at: now)
    }

    func testCoverageAndMandatoryEvidence() throws {
        XCTAssertEqual(Set(Catalog.all.map(\.id)).count, 95)
        XCTAssertEqual(plan.selected.count, 50)
        XCTAssertEqual(plan.unavailable.count, 50)
        XCTAssertEqual(plan.selected.first, "PH-09")
        XCTAssertEqual(RiskEngine.critical.count, 27)
        XCTAssertEqual(report([]).tested, 0)
        XCTAssertEqual(report(complete).verdict, .noIssueInTestedScope)
        XCTAssertEqual(report(complete, handover: false).verdict, .pause)
        for id in RiskEngine.critical {
            let partial = complete.filter { $0.testID != id }
            XCTAssertEqual(report(partial).verdict, .pause, id)
            for outcome in [Outcome.notApplicable, .unverified(.denied), .warning, .fail] {
                let original = try XCTUnwrap(complete.first { $0.testID == id })
                XCTAssertNotEqual(report(partial + [attempt(id, outcome, original.source)]).verdict,
                                  .noIssueInTestedScope, id)
            }
            XCTAssertEqual(report(partial + [attempt(id, .pass, .seller)]).verdict, .pause)
        }
    }

    func testPartialNetworkEvidenceCannotClearCriticalChecks() {
        XCTAssertEqual(report([attempt("NW-03", .unverified(.timedOut), .app)]).outcomes["NW-03"], .unverified(.timedOut))
        XCTAssertEqual(report([attempt("NW-05", .unverified(.skipped))]).outcomes["NW-05"], .unverified(.skipped))
        XCTAssertEqual(report([attempt("AU-02", .warning, .buyer, .investigate)]).outcomes["AU-02"], .warning)
        for (id, source) in [("NW-03", Source.app), ("NW-05", .buyer), ("AU-02", .buyer)] {
            let attempts = complete.filter { $0.testID != id } + [attempt(id, .pass, source)]
            XCTAssertEqual(report(attempts).verdict, .pause)
            XCTAssertNotEqual(report(attempts).outcomes[id], .pass)
        }
    }

    func testPriorityAndHistory() throws {
        let blocked = complete + [attempt("HO-03", .fail)]
        XCTAssertEqual(report(blocked).verdict, .doNotProceed)
        XCTAssertEqual(report(blocked + [attempt("BT-11", .warning, .app, .unsafe)]).verdict, .stop)
        XCTAssertEqual(report([attempt("PH-09", .fail)]).verdict, .stop)
        XCTAssertEqual(report(complete + [attempt("ST-01", .warning, .app),
                                         attempt("ID-07", .pass, .settings, .investigate)]).verdict, .pause)
        let partial = complete.filter { $0.testID != "PH-01" }
        XCTAssertEqual(report(partial).verdict, .review)
        XCTAssertEqual(report(partial + [attempt("PH-01", .warning)]).tested, 50)
        let conflict = report(complete + [attempt("PH-01", .fail)])
        XCTAssertEqual(conflict.verdict, .pause)
        XCTAssertEqual(conflict.tested, 49)
        let decoded = try JSONDecoder().decode(ReportSnapshot.self, from: JSONEncoder().encode(conflict))
        XCTAssertEqual(decoded.attempts.count, 51)
        XCTAssertEqual(decoded.id, conflict.id)
    }

    func testApplicability() {
        XCTAssertNil(Registry.profile(for: "iPhone17,30"))
        XCTAssertEqual(Registry.profile(for: "iPhone16,1")?.controls, [.action])
        XCTAssertEqual(Registry.profile(for: "iPhone17,3")?.controls, [.action, .cameraControl])
        for state in [Capability.absent, .unknown] {
            let full = InspectionPlan(scope: .full, identifier: "iPhone15,4", osMajor: 17,
                                      hasSecondPhone: false, cameraControl: state)
            XCTAssertEqual(full.unavailable["NW-05"], .missingAccessory)
            let snapshot = RiskEngine.evaluate(sessionID: UUID(), plan: full, attempts: [],
                                               handoverConfirmed: false, at: now)
            XCTAssertEqual(snapshot.eligible, state == .absent ? 88 : 89)
            XCTAssertEqual(snapshot.omitted.count, 6)
        }
    }
}
