#if DEBUG
import UIKit
import CoreHaptics

struct PowerSnapshot {
    let charge: Int?
    let state: String
    let thermal: String
    let supportsHaptics: Bool
    let date: Date

    @MainActor static var canRequestHaptics: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
        #endif
    }

    @MainActor static func requestTap() {
        #if !targetEnvironment(simulator)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    enum ChargingResult { case needsUnplugging, connected, inconclusive }

    @MainActor static func watchCharging(continueWatching: () -> Bool,
                                         countdown: (Int) -> Void) async throws -> ChargingResult {
        #if targetEnvironment(simulator)
        return .inconclusive
        #else
        let device = UIDevice.current
        let previous = device.isBatteryMonitoringEnabled
        device.isBatteryMonitoringEnabled = true
        defer { device.isBatteryMonitoringEnabled = previous }
        guard device.batteryState == .unplugged else { return .needsUnplugging }
        for second in (1...30).reversed() {
            countdown(second)
            try await Task.sleep(for: .seconds(1))
            guard continueWatching() else { throw CancellationError() }
            switch device.batteryState {
            case .charging, .full: return .connected
            case .unplugged: continue
            default: return .inconclusive
            }
        }
        return .inconclusive
        #endif
    }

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
                    supportsHaptics: canRequestHaptics, date: Date())
        #endif
    }
}
#endif
