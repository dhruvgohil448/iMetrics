import Foundation

enum Control: String { case silentSwitch, action, cameraControl, home, sideTouchID }
enum RearLens: String { case main, ultraWide, telephoto }
enum Port: String { case lightning = "Lightning", usbC = "USB-C" }

struct ModelProfile: Identifiable {
    let id: String
    let name: String
    let supportArticle: Int
    let minimumOS: Int
    let capacities: [Int]
    let controls: Set<Control>
    let lenses: Set<RearLens>
    let refreshHz: Int
    var port: Port { controls.contains(.home) ? .lightning : .usbC }
    var dualDisplay: Bool { id == "iPhone19,4" }
    var biometry: String { controls.contains(.home) || controls.contains(.sideTouchID) ? "Touch ID" : "Face ID" }
    var telephoto: Bool { lenses.contains(.telephoto) }
    var specification: URL? { URL(string: "https://support.apple.com/en-us/\(supportArticle)") }

    var controlSummary: String {
        if controls.contains(.sideTouchID) { return "Touch ID side button, Camera Control" }
        let key = controls.contains(.action) ? "Action button" : "Ring/Silent switch"
        if controls.contains(.home) { return key + ", Home button" }
        return controls.contains(.cameraControl) ? key + ", Camera Control" : key
    }
    var cameraSummary: String {
        [RearLens.main, .ultraWide, .telephoto].filter(lenses.contains).map {
            switch $0 {
            case .main: return "Main"
            case .ultraWide: return "Ultra Wide"
            case .telephoto: return "Telephoto"
            }
        }.joined(separator: ", ")
    }

    init(_ id: String, _ name: String, _ article: Int, _ os: Int, _ capacities: [Int],
         _ controls: Set<Control>, _ lenses: Set<RearLens>, _ hz: Int) {
        self.id = id
        self.name = name
        supportArticle = article
        minimumOS = os
        self.capacities = capacities
        self.controls = controls
        self.lenses = lenses
        refreshHz = hz
    }
}

// Expected hardware only. Model identifiers are lookup hints, never proof of identity.
// Identifier reference: https://github.com/devicekit/DeviceKit/blob/master/Source/Device.generated.swift
// Each profile links to its matching Apple specification. No region or SIM inference.
enum Registry {
    static let version = 3
    static let profiles: [ModelProfile] = {
        let single: Set<RearLens> = [.main]
        let dual: Set<RearLens> = [.main, .ultraWide]
        let triple: Set<RearLens> = [.main, .ultraWide, .telephoto]
        let camera: Set<Control> = [.action, .cameraControl]
        let standard = [128, 256, 512]
        let pro = [128, 256, 512, 1024]
        let large = [256, 512, 1024]
        return [
            .init("iPhone14,6", "iPhone SE (3rd generation)", 111866, 17, [64, 128, 256], [.home, .silentSwitch], single, 60),
            .init("iPhone15,4", "iPhone 15", 111831, 17, standard, [.silentSwitch], dual, 60),
            .init("iPhone15,5", "iPhone 15 Plus", 111830, 17, standard, [.silentSwitch], dual, 60),
            .init("iPhone16,1", "iPhone 15 Pro", 111829, 17, pro, [.action], triple, 120),
            .init("iPhone16,2", "iPhone 15 Pro Max", 111828, 17, large, [.action], triple, 120),
            .init("iPhone17,3", "iPhone 16", 121029, 18, standard, camera, dual, 60),
            .init("iPhone17,4", "iPhone 16 Plus", 121030, 18, standard, camera, dual, 60),
            .init("iPhone17,1", "iPhone 16 Pro", 121031, 18, pro, camera, triple, 120),
            .init("iPhone17,2", "iPhone 16 Pro Max", 121032, 18, large, camera, triple, 120),
            .init("iPhone17,5", "iPhone 16e", 122208, 18, standard, [.action], single, 60),
            .init("iPhone18,3", "iPhone 17", 125089, 26, [256, 512], camera, dual, 120),
            .init("iPhone18,1", "iPhone 17 Pro", 125090, 26, large, camera, triple, 120),
            .init("iPhone18,2", "iPhone 17 Pro Max", 125091, 26, [256, 512, 1024, 2048], camera, triple, 120),
            .init("iPhone18,4", "iPhone Air", 125092, 26, large, camera, single, 120),
            .init("iPhone19,4", "iPhone Duo", 148588, 27, [256, 512, 1024, 2048], [.sideTouchID, .cameraControl], dual, 120),
            .init("iPhone18,5", "iPhone 17e", 126470, 26, [256, 512], [.action], single, 60)
        ]
    }()

    static func profile(for identifier: String) -> ModelProfile? {
        profiles.first { $0.id == identifier }
    }

    static func named(_ name: String?) -> ModelProfile? {
        profiles.first { $0.name == name }
    }

    static func storageLabel(_ gb: Int) -> String {
        gb >= 1024 && gb.isMultiple(of: 1024) ? "\(gb / 1024) TB" : "\(gb) GB"
    }
}

extension ModelProfile {
    func expectation(for check: String) -> String? {
        switch check {
        case "ID-01": return name + " · " + capacities.map(Registry.storageLabel).joined(separator: ", ")
        case "PH-07", "BT-07", "BT-08", "BT-09": return port.rawValue + " connector"
        case "PH-06", "CA-01", "CA-02", "CA-03": return "Rear cameras · " + cameraSummary
        case "BI-01", "BI-02", "BI-03": return biometry
        case "CT-01", "CT-02", "CT-03": return controlSummary
        case "DS-10": return "Up to \(refreshHz) Hz"
        default: return nil
        }
    }
}
