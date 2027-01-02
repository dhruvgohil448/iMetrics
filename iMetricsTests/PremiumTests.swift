#if DEBUG && targetEnvironment(simulator)
import PDFKit
import StoreKitTest
import XCTest
@testable import iMetrics

final class PremiumTests: XCTestCase {
    func testResetInstructionsAreDistinctFromPDFObservations() throws {
        var notes = BuyerChecklist(handover: false)
        for step in notes.steps { notes.record(.observed, for: step.id) }
        let text = try XCTUnwrap(PDFDocument(data: BuyerNotesPDF(notes).data)?.string)
        XCTAssertTrue(text.contains("Guidance only"))
        XCTAssertTrue(text.contains("Backup and consent"))
        XCTAssertFalse(text.contains("Online activation"))
    }

    func testBuyerPDFPreservesWarningsAndScope() throws {
        var notes = BuyerChecklist(handover: false)
        notes.record(.concern, for: "ID-01")
        notes.record(.skipped, for: "ID-04")
        notes.stop()
        let pdf = try XCTUnwrap(PDFDocument(data: BuyerNotesPDF(notes).data))
        let text = try XCTUnwrap(pdf.string)
        XCTAssertTrue(text.contains("STOP"))
        XCTAssertTrue(text.contains("Skipped"))
        XCTAssertTrue(text.contains("Unanswered"))
        XCTAssertTrue(text.contains("Needs review"))
        XCTAssertTrue(text.contains("unverified"))
        XCTAssertFalse(text.contains("HO-03"))
    }

    @MainActor
    func testOneTimePurchaseAndRefund() async throws {
        let config = """
        {
          "identifier":"1B9A1B04-942B-4429-B188-60A360469865",
          "nonRenewingSubscriptions":[],
          "products":[{
            "displayPrice":"99","familyShareable":false,"internalID":"992021",
            "localizations":[{"description":"PDF export","displayName":"Premium","locale":"en_US"}],
            "productID":"imetrics.premium.lifetime","referenceName":"Premium","type":"NonConsumable"
          }],
          "settings":{"_storefront":"IND","_locale":"en_US"},
          "subscriptionGroups":[],"version":{"major":3,"minor":0}
        }
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".storekit")
        try Data(config.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let access = PremiumAccess()
        // On cold simulator launches StoreKit can miss the initial catalog registration.
        // Recreate the local test session before retrying. Never retry a purchase.
        func openCatalog() async throws -> SKTestSession {
            let session = try SKTestSession(contentsOf: url)
            session.resetToDefaultState()
            session.disableDialogs = true
            session.clearTransactions()
            for _ in 0..<12 {
                await access.loadOffer()
                if access.product != nil { break }
                try await Task.sleep(for: .milliseconds(250))
            }
            return session
        }
        var store = try await openCatalog()
        if access.product == nil { store = try await openCatalog() }
        defer { store.clearTransactions() }
        await access.refresh()
        XCTAssertFalse(access.unlocked)
        let product = try XCTUnwrap(access.product, "StoreKit test catalog did not load")
        XCTAssertEqual(product.id, PremiumAccess.productID)
        await access.purchase()
        XCTAssertTrue(access.purchased, access.message ?? "")
        let reopened = PremiumAccess()
        let listener = Task { await reopened.observe() }
        defer { listener.cancel() }
        await reopened.refresh()
        XCTAssertTrue(reopened.unlocked)
        for _ in 0..<30 where store.allTransactions().isEmpty {
            try await Task.sleep(for: .milliseconds(100))
        }
        let transaction = try XCTUnwrap(store.allTransactions().first)
        try store.refundTransaction(identifier: transaction.identifier)
        // StoreKit sends refunds asynchronously through Transaction.updates.
        for _ in 0..<50 where reopened.unlocked {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(reopened.unlocked)
        await reopened.refresh()
        XCTAssertFalse(reopened.unlocked)

        store.askToBuyEnabled = true
        defer { store.askToBuyEnabled = false }
        await reopened.loadOffer()
        await reopened.purchase()
        XCTAssertFalse(reopened.unlocked)
        XCTAssertEqual(reopened.message, "Waiting for purchase approval.")
    }
}
#endif
