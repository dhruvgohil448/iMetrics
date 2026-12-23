#if DEBUG
import XCTest
@testable import iMetrics

final class DeviceProfileTests: XCTestCase {
    func testProfilesAreExactAndComplete() throws {
        XCTAssertEqual(Set(Registry.profiles.map(\.id)).count, 16)
        XCTAssertEqual(Set(DeviceDetails.models).count, Registry.profiles.count)
        for profile in Registry.profiles {
            XCTAssertEqual(Registry.named(profile.name)?.id, profile.id)
            XCTAssertEqual(Registry.profile(for: profile.id)?.name, profile.name)
            XCTAssertEqual(profile.specification?.host, "support.apple.com")
        }
        XCTAssertNil(Registry.profile(for: "Simulator"))
        XCTAssertNil(Registry.profile(for: "iPhone18,30"))
        XCTAssertNil(Registry.named("iPhone 16 Ultra"))
        let se = try XCTUnwrap(Registry.profile(for: "iPhone14,6"))
        XCTAssertEqual(se.biometry, "Touch ID")
        XCTAssertEqual(se.port, .lightning)
        XCTAssertTrue(se.controls.contains(.home))
        let pro = try XCTUnwrap(Registry.profile(for: "iPhone17,1"))
        XCTAssertTrue(pro.telephoto)
        XCTAssertTrue(pro.controls.contains(.cameraControl))
        let e = try XCTUnwrap(Registry.profile(for: "iPhone17,5"))
        XCTAssertEqual(e.lenses, [.main])
        XCTAssertEqual(e.controls, [.action])
        XCTAssertEqual(Registry.named("iPhone Air")?.lenses, [.main])
        XCTAssertEqual(Registry.named("iPhone 17 Pro Max")?.capacities.last, 2048)
    }

    func testStorageAndIdentityWarnings() {
        var details = DeviceDetails(settingsModel: "iPhone 16 Pro Max", capacityGB: 128)
        XCTAssertEqual(details.discrepancies(identifier: "iPhone17,2").count, 1)
        XCTAssertEqual(details.discrepancies(identifier: "iPhone17,1").count, 2)
        details.capacityGB = 1024
        XCTAssertTrue(details.discrepancies(identifier: "iPhone17,2").isEmpty)
        XCTAssertTrue(details.discrepancies(identifier: "Simulator").isEmpty)
        XCTAssertEqual(details.summary, "iPhone 16 Pro Max · 1 TB")
        XCTAssertTrue(DeviceDetails().discrepancies(identifier: "unknown").isEmpty)
    }

    func testGuidesRespectModelAndEnvironment() {
        func ids(_ model: String, simulator: Bool = false, os: String = "18") -> Set<String> {
            let session = Inspection(id: UUID(), created: Date(), scope: .full, secondPhone: false,
                                     model: model, os: os, build: "1", simulator: simulator,
                                     deviceDetails: DeviceDetails(settingsModel: "iPhone 16 Pro"))
            return Set(Guide.selected(for: session).map(\.id))
        }
        XCTAssertFalse(ids("iPhone19,4", os: "27").contains("CT-02"))
        XCTAssertTrue(ids("iPhone19,4", os: "27").contains("CT-03"))
        XCTAssertTrue(ids("iPhone17,1").contains("CT-03"))
        XCTAssertTrue(ids("iPhone17,5").contains("CT-02"))
        XCTAssertFalse(ids("iPhone17,5").contains("CT-03"))
        XCTAssertFalse(ids("iPhone17,1", simulator: true).contains("CT-03"))
        XCTAssertFalse(ids("iPhone17,1", os: "17").contains("CT-02"))
        XCTAssertFalse(ids("Unknown").contains("CT-03"))
    }

    func testAccessoryReasonsAndFrozenSnapshot() throws {
        var session = Inspection(id: UUID(), created: Date(), scope: .full, secondPhone: false,
                                 model: "iPhone17,1", os: "18.1", build: "1", simulator: false,
                                 deviceDetails: DeviceDetails())
        let original = session.snapshot(at: Date())
        for (id, accessory) in ["NW-05": Accessory.secondPhone, "BT-07": .charger,
                                "NW-01": .wifi, "NW-07": .bluetooth, "BT-10": .pad] {
            XCTAssertEqual(session.plan.missing[id], accessory)
            XCTAssertEqual(original.outcomes[id], .unverified(.missingInput))
        }
        session.deviceDetails?.charger = true
        XCTAssertEqual(session.plan.unavailable["BT-07"], .awaitingValidation)
        XCTAssertEqual(original.planReason("BT-07"), "Cable and charger needed")
        XCTAssertEqual(original.tested, 0)
        let data = try JSONEncoder().encode(original)
        let copy = try JSONDecoder().decode(ReportSnapshot.self, from: data)
        XCTAssertEqual(copy.planReasons, original.planReasons)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "planReasons")
        let old = try JSONDecoder().decode(ReportSnapshot.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(old.planReason("BT-07"), "No recorded reason")
    }
}
#endif
