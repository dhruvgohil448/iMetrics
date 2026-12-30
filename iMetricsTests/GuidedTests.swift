#if DEBUG
import XCTest
import PDFKit
@testable import iMetrics

final class GuidedTests: XCTestCase {
    private func makeSession(_ scope: Scope = .quick) -> Inspection {
        Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: false, model: "Simulator",
                   os: "17", build: "2", simulator: true, consent: Consent(version: 1, granted: Date()))
    }

    func testPersonalChecksSkipPurchaseQuestionsAndKeepSkippedEvidence() {
        for scope in [Scope.quick, .full] {
            var session = makeSession(scope)
            session.preflight = Preflight(buying: false)
            XCTAssertEqual(FirstChecks(session).questions.map(\.id), ["PH-01", "PH-02", "PH-03"])
            XCTAssertFalse(GuideProgress.questions(for: session).contains { $0.group == .identity })
            XCTAssertTrue(session.record("PH-01", answer: "Skip for now", at: Date()))
            XCTAssertEqual(FirstChecks(session).question?.id, "PH-02")
            XCTAssertEqual(FirstChecks(session).skipped, 1)
            XCTAssertEqual(session.observations.last?.attempt.outcome, .unverified(.skipped))
        }
    }

    @MainActor
    func testTouchFollowUpRequiresOpeningQuestionsAndYieldsToSafety() {
        for buying in [true, false] {
            var session = makeSession()
            session.preflight = Preflight(buying: buying)
            for question in FirstChecks(session).questions {
                XCTAssertTrue(session.record(question.id, answer: "Skip for now", at: Date()))
            }
            XCTAssertEqual(PilotModel.resumePage(for: session), .firstChecks)
            session.pending = Date()
            session.finish(cells: [], reason: .skipped, durationMS: 0, at: Date())
            XCTAssertEqual(session.records.last?.attempt.outcome, .unverified(.skipped))
            XCTAssertEqual(PilotModel.resumePage(for: session), .afterTouch)
            session.pendingPattern = .white
            XCTAssertTrue(session.recordPattern(.white, response: .clear, at: Date()))
            XCTAssertEqual(PilotModel.resumePage(for: session), .overview)
            session.safetyStop = true
            XCTAssertEqual(PilotModel.resumePage(for: session), .results)
        }
    }

    func testPowerChecksRequireDeviceAndNeverGrantPass() throws {
        var simulator = makeSession()
        var session = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                                 model: "iPhone17,1", os: "18", build: "1", simulator: false,
                                 consent: Consent(version: 1, granted: Date()))
        session.deviceDetails = DeviceDetails()
        XCTAssertFalse(session.record("BT-07", answer: Guide.wired.answers[0].label, at: Date()))
        session.deviceDetails?.charger = true
        for guide in [Guide.haptics, Guide.wired, Guide.speaker] {
            XCTAssertFalse(simulator.record(guide.id, answer: guide.answers[0].label, at: Date()))
            XCTAssertFalse(Guide.selected(for: session).contains { $0.id == guide.id })
            for choice in guide.answers {
                XCTAssertTrue(session.record(guide.id, answer: choice.label, at: Date()))
                let attempt = try XCTUnwrap(session.observations.last?.attempt)
                XCTAssertEqual(attempt.source, .buyer)
                XCTAssertNotEqual(attempt.outcome, .pass)
            }
        }
        try InspectionLibrary(active: session).validate()
    }

    func testCameraReviewCannotGrantHardwarePass() throws {
        var simulator = makeSession()
        XCTAssertFalse(simulator.record("CA-01", answer: "Skip for now", at: Date()))
        var session = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                                 model: "iPhone17,1", os: "18", build: "1", simulator: false,
                                 consent: Consent(version: 1, granted: Date()))
        for step in [CameraStep.far, .front, .ultraWide] {
            let guide = step.guide
            XCTAssertFalse(Guide.selected(for: session).contains { $0.id == guide.id })
            XCTAssertTrue(session.record(guide.id, answer: guide.answers[0].label, at: Date()))
            XCTAssertEqual(session.observations.last?.attempt.source, .buyer)
            XCTAssertNotEqual(session.snapshot(at: Date()).outcomes[guide.id], .pass)
            XCTAssertTrue(session.record(guide.id, answer: guide.answers[1].label, at: Date()))
            XCTAssertEqual(session.observations.last?.attempt.finding, .investigate)
        }
        XCTAssertEqual(GuideProgress(session).recorded, 0)
        XCTAssertNoThrow(try InspectionLibrary(active: session).validate())
    }

    func testGuidedProgressSurvivesSkipsRetriesAndOutOfOrderAnswers() throws {
        var session = makeSession()
        XCTAssertEqual(GuideProgress(session).next?.id, "ID-01")
        XCTAssertTrue(session.record("ID-02", answer: "Skip for now", at: Date()))
        XCTAssertEqual(GuideProgress(session).next?.id, "ID-01")
        XCTAssertEqual(GuideProgress(session).skipped, 1)
        XCTAssertTrue(session.record("ID-02", answer: "All details match", at: Date()))
        XCTAssertEqual(GuideProgress(session).skipped, 0)
        XCTAssertEqual(GuideProgress(session).recorded, 1)
        for guide in Guide.selected(for: session) where guide.id != "ID-02" {
            XCTAssertTrue(session.record(guide.id, answer: "Skip for now", at: Date()))
        }
        let restored = try JSONDecoder().decode(Inspection.self, from: JSONEncoder().encode(session))
        let progress = GuideProgress(restored)
        XCTAssertNil(progress.next)
        XCTAssertEqual(progress.remaining, 0)
        XCTAssertEqual(progress.skipped, progress.total - 1)
        XCTAssertLessThan(restored.snapshot(at: Date()).tested, progress.recorded)
    }

    func testLensChoicesAndPlanRestrictions() throws {
        XCTAssertEqual(CameraStep.choices(scope: .quick, ultraWide: true, telephoto: true), [.near, .front, .ultraWide])
        XCTAssertEqual(CameraStep.choices(scope: .full, ultraWide: false, telephoto: false), [.near, .front])
        XCTAssertEqual(CameraStep.choices(scope: .full, ultraWide: true, telephoto: true), [.near, .front, .ultraWide, .telephoto])
        for scope in [Scope.quick, .full] {
            var session = Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: false,
                                     model: "iPhone17,1", os: "18", build: "1", simulator: false,
                                     consent: Consent(version: 1, granted: Date()))
            XCTAssertFalse(Guide.selected(for: session).contains { ["AU-02", "AU-03", "SN-05", "NW-05"].contains($0.id) })
            let guide = CameraStep.telephoto.guide
            XCTAssertEqual(guide.id, "CA-03")
            XCTAssertEqual(session.record(guide.id, answer: guide.answers[0].label, at: Date()), scope == .full)
            XCTAssertNotEqual(session.observations.last?.attempt.outcome, .pass)
            try InspectionLibrary(active: session).validate()
        }
    }

    func testButtonReviewMatchesModelAndPreservesConcerns() throws {
        let se = "iPhone14,6"
        let modern = "iPhone17,1"
        XCTAssertEqual(ReviewChecklist.buttons.fields(for: se).last, "Home")
        XCTAssertFalse(ReviewChecklist.buttons.fields(for: modern).contains("Home"))
        let summary = ReviewChecklist.buttons.summary(for: se, selections: ["Side": .observed, "Home": .concern])
        XCTAssertNil(ReviewChecklist.buttons.answer(summary, model: modern))
        XCTAssertNil(ReviewChecklist.buttons.answer(ReviewChecklist.buttons.summary(for: se, selections: [:]), model: se))
        var session = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                                 model: se, os: "18", build: "1", simulator: false,
                                 consent: Consent(version: 1, granted: Date()))
        XCTAssertFalse(session.record("CT-01", answer: "All passed", at: Date()))
        XCTAssertTrue(session.record("CT-01", answer: summary, at: Date()))
        XCTAssertEqual(session.observations.last?.attempt.finding, .investigate)
        let retry = ReviewChecklist.buttons.summary(for: se, selections: ["Home": .observed])
        XCTAssertTrue(session.record("CT-01", answer: retry, at: Date()))
        XCTAssertEqual(session.observations.last?.attempt.outcome, .unverified(.missingInput))
        try InspectionLibrary(active: session).validate()
    }

    func testCallsKeepDirectionsSeparateAndRejectFreeText() throws {
        var session = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: true,
                                 model: "iPhone17,1", os: "18", build: "1", simulator: false,
                                 consent: Consent(version: 1, granted: Date()))
        let summary = ReviewChecklist.calls.summary(for: session.model,
            selections: ["Outgoing call": .observed, "Received SMS": .concern])
        XCTAssertTrue(summary.contains("Incoming call – Not checked"))
        XCTAssertTrue(summary.contains("Sent SMS – Not checked"))
        XCTAssertFalse(session.record("NW-05", answer: summary + " 12345", at: Date()))
        XCTAssertFalse(session.record("CT-01", answer: summary, at: Date()))
        XCTAssertTrue(session.record("NW-05", answer: summary, at: Date()))
        XCTAssertEqual(session.observations.last?.attempt.outcome, .warning)
        try InspectionLibrary(active: session).validate()
    }

    func testEveryGuideIsScopedAndCannotWriteAutomaticResults() throws {
        let full = Inspection(id: UUID(), created: Date(), scope: .full, secondPhone: true,
                              model: "iPhone17,1", os: "18", build: "1", simulator: false,
                              consent: Consent(version: 1, granted: Date()))
        let quick = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: true,
                               model: "iPhone17,1", os: "18", build: "1", simulator: false)
        XCTAssertEqual(Guide.all.count, 34)
        XCTAssertEqual(Set(Guide.all.map(\.id)).count, 34)
        for guide in Guide.all {
            let definition = try XCTUnwrap(Catalog.all.first { $0.id == guide.id })
            XCTAssertNotEqual(definition.mode, .automated)
            XCTAssertEqual(Guide.selected(for: quick).contains { $0.id == guide.id }, definition.depth == .quick)
            for answer in guide.answers {
                var session = full
                XCTAssertTrue(session.record(guide.id, answer: answer.label, at: Date()))
                XCTAssertNoThrow(try InspectionLibrary(active: session).validate())
                XCTAssertEqual(session.observations.first?.attempt.source, guide.source)
                if guide.source == .seller { XCTAssertEqual(session.snapshot(at: Date()).tested, 0) }
            }
        }
        var session = quick
        XCTAssertFalse(session.record("DS-06", answer: "No visible issue", at: Date()))
        XCTAssertFalse(session.record("BT-03", value: 0, at: Date()))
        XCTAssertFalse(session.record("ID-08", answer: "Made up answer", at: Date()))
        session.consent = nil
        XCTAssertFalse(session.record("ID-01", answer: "All details match", at: Date()))
    }

    func testConflictsBlockersAndSafety() {
        var session = makeSession()
        XCTAssertTrue(session.record("ID-01", answer: "Mismatch", at: Date()))
        XCTAssertTrue(session.record("ID-01", answer: "All details match", at: Date()))
        XCTAssertEqual(session.observations.last?.retryOf, session.observations.first?.id)
        XCTAssertEqual(session.snapshot(at: Date()).status("ID-01"), "Conflicting evidence")
        XCTAssertTrue(session.record("ID-06", answer: "Confirmed blocked, lost or stolen", at: Date()))
        XCTAssertTrue(session.record("ID-06", answer: "All lookups clear", at: Date()))
        XCTAssertEqual(session.snapshot(at: Date()).verdict, .doNotProceed)
        XCTAssertTrue(session.record("PH-04", answer: "Lifted or separating", at: Date()))
        XCTAssertTrue(session.stopped)
        XCTAssertFalse(session.record("BT-02", value: 90, at: Date()))
        XCTAssertEqual(session.snapshot(at: Date()).verdict, .stop)
    }

    func testDisplayResponsesNeverPassAndPreserveWarnings() throws {
        var session = makeSession()
        for pattern in Pattern.allCases {
            session.pendingPattern = pattern
            XCTAssertTrue(session.recordPattern(pattern, response: .clear, at: Date()))
        }
        XCTAssertEqual(session.viewedPatterns, 6)
        XCTAssertEqual(session.snapshot(at: Date()).tested, 0)
        session.pendingPattern = .blue
        XCTAssertTrue(session.recordPattern(.blue, response: .pixels, at: Date()))
        session.pendingPattern = .blue
        XCTAssertTrue(session.recordPattern(.blue, response: .timedOut, at: Date()))
        XCTAssertEqual(session.displayHistory.last?.retryOf, session.displayHistory.dropLast().last?.id)
        XCTAssertTrue(session.snapshot(at: Date()).concerns.contains { $0.testID == "DS-01" && $0.reason == "Unresolved finding" })
        XCTAssertNoThrow(try InspectionLibrary(active: session).validate())
        session.thermalStopAt = Date()
        XCTAssertEqual(session.snapshot(at: Date()).verdict, .stop)
        XCTAssertFalse(session.recordPattern(.white, response: .clear, at: Date()))
    }

    func testPatternRecoveryAfterTermination() async throws {
        let store = InspectionStore(url: URL.temporaryDirectory.appending(path: UUID().uuidString))
        var session = makeSession()
        XCTAssertFalse(session.recordPattern(.green, response: .clear, at: Date()))
        session.pendingPattern = .green
        XCTAssertFalse(session.record("BT-02", value: 98, at: Date()))
        var library = InspectionLibrary(active: session)
        library.archive(at: Date())
        XCTAssertTrue(library.history.isEmpty)
        try await store.save(library)
        let reopened = try await store.load()
        XCTAssertNil(reopened.active?.pendingPattern)
        XCTAssertEqual(reopened.active?.displayHistory.last?.response, .interrupted)
        let second = try await store.load()
        XCTAssertEqual(second.active?.displayHistory.count, 1)
        XCTAssertEqual(second.active?.viewedPatterns, 0)
        try await store.save(InspectionLibrary())
    }

    func testDevelopmentCopyRequiresConsentAndOpensInViewer() throws {
        var inspection = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                                    model: "iPhone17,1", os: "18", build: "1", simulator: false)
        XCTAssertNil(DevelopmentFile(PilotPDF(session: inspection, at: Date())))
        inspection.consent = Consent(version: 1, granted: Date())
        inspection.name = "Private name"
        let preview = PilotPDF(session: inspection, at: Date())
        XCTAssertNotNil(DevelopmentFile(preview))
        let report = try ViewerReport(name: "Development", data: preview.data)
        XCTAssertFalse(report.document.string?.contains("Private name") ?? true)
        for index in 0..<report.document.pageCount {
            let text = try XCTUnwrap(report.document.page(at: index)?.string)
            XCTAssertTrue(text.contains("DEVELOPMENT ONLY"))
            XCTAssertTrue(text.contains("Unsigned development preview"))
        }
    }

    func testNumbersStorageAndPDF() async throws {
        var session = makeSession(.full)
        session.name = "Personal inspection"
        session.deviceDetails = DeviceDetails(settingsModel: "iPhone 15", capacityGB: 128, askingPrice: 987654)
        XCTAssertFalse(session.record("BT-02", value: 101, at: Date()))
        XCTAssertFalse(session.record("BT-03", value: -1, at: Date()))
        XCTAssertTrue(session.record("BT-03", value: 0, at: Date()))
        XCTAssertTrue(session.record("BT-02", value: 83, at: Date()))
        XCTAssertTrue(session.record("ID-08", answer: "Confirmed incompatible", at: Date()))
        var library = InspectionLibrary(active: session)
        library.archive(at: Date())
        let store = InspectionStore(url: URL.temporaryDirectory.appending(path: UUID().uuidString))
        try await store.save(library)
        let restored = try await store.load()
        let item = try XCTUnwrap(restored.history.first)
        XCTAssertEqual(item.session.observations.count, 3)
        XCTAssertEqual(item.report.verdict, .doNotProceed)
        let preview = PilotPDF(session: item.session, at: item.report.generatedAt, snapshot: item.report)
        let text = try XCTUnwrap(PDFDocument(data: preview.data)?.string)
        XCTAssertTrue(text.contains("83% maximum capacity"))
        XCTAssertTrue(text.contains("Do not proceed"))
        XCTAssertTrue(text.contains("0 cycles"))
        XCTAssertFalse(text.contains("987654"))
        XCTAssertFalse(text.contains("Personal inspection"))
        XCTAssertFalse(text.contains("Buyer-entered device details"))
        XCTAssertNil(DevelopmentFile(preview))
        try await store.save(InspectionLibrary())
    }
}
#endif
