#if DEBUG
import UIKit
import CoreHaptics

struct PowerSnapshot {
    let charge: Int?
    let state: String
    let thermal: String
    let supportsHaptics: Bool
    let date: Date

    static func percent(_ level: Float) -> Int? {
        guard level.isFinite, (0...1).contains(level) else { return nil }
        return Int((level * 100).rounded())
    }

    @MainActor static func read() -> Self? {
        #if targetEnvironment(simulator)
        return nil
        #else
        let device = UIDevice.current
        let previous = device.isBatteryMonitoringEnabled
        device.isBatteryMonitoringEnabled = true
        defer { device.isBatteryMonitoringEnabled = previous }
        let state = switch device.batteryState {
        case .charging: "Charging"
        case .full: "Full"
        case .unplugged: "Unplugged"
        default: "Unknown"
        }
        let thermal = switch ProcessInfo.processInfo.thermalState {
        case .nominal: "Nominal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        @unknown default: "Unknown"
        }
        return Self(charge: percent(device.batteryLevel), state: state, thermal: thermal,
                    supportsHaptics: CHHapticEngine.capabilitiesForHardware().supportsHaptics, date: Date())
        #endif
    }
}
#endif
