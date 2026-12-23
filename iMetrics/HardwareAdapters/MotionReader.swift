#if DEBUG
import CoreMotion
import Combine

@MainActor
final class MotionReader: ObservableObject {
    private let manager = CMMotionManager()
    @Published private(set) var trace: MotionTrace?
    @Published private(set) var prompt = ""
    @Published private(set) var running = false
    private var task: Task<Void, Never>?

    func available(_ kind: MotionKind) -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return kind == .rotation ? manager.isGyroAvailable : manager.isAccelerometerAvailable
        #endif
    }

    func start(_ kind: MotionKind) {
        guard !running, available(kind) else { return }
        trace = MotionTrace(kind: kind)
        running = true
        prompt = "Hold still"
        let start = ContinuousClock.now
        if kind == .rotation {
            manager.gyroUpdateInterval = 1 / 40.0
            manager.startGyroUpdates()
        } else {
            manager.accelerometerUpdateInterval = 1 / 40.0
            manager.startAccelerometerUpdates()
        }
        task = Task { [weak self] in
            var previous: Double?
            while !Task.isCancelled {
                guard let self else { return }
                let elapsed = start.duration(to: .now)
                if elapsed >= .seconds(5) {
                    stop(trace?.feedback ?? "No readings")
                    return
                }
                if elapsed >= .seconds(2), prompt == "Hold still" { prompt = "Gently tilt and turn" }
                if kind == .rotation, let data = manager.gyroData, data.timestamp != previous {
                    let v = data.rotationRate
                    trace?.append(.init(v.x, v.y, v.z), at: data.timestamp)
                    previous = data.timestamp
                } else if kind == .acceleration, let data = manager.accelerometerData, data.timestamp != previous {
                    let v = data.acceleration
                    trace?.append(.init(v.x, v.y, v.z), at: data.timestamp)
                    previous = data.timestamp
                }
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
    }

    func stop(_ message: String = "Measurement interrupted. Retry when ready.") {
        task?.cancel()
        task = nil
        manager.stopGyroUpdates()
        manager.stopAccelerometerUpdates()
        if running { prompt = message }
        running = false
    }
}
#endif
