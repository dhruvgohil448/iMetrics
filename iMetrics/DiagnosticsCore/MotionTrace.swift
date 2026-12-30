#if DEBUG
import Foundation

enum MotionKind: String, CaseIterable {
    case acceleration = "Accelerometer"
    case rotation = "Gyroscope"
}

struct MotionTrace {
    let kind: MotionKind
    private(set) var count = 0
    private var first = 0.0
    private var last = 0.0
    private var invalid = false
    private var baseline = SIMD3<Double>.zero
    private var restCount = 0
    private var restPeak = 0.0
    private var movementStart: Double?
    private var consecutive = 0
    private(set) var longestMovement = 0.0
    private(set) var axisChange = SIMD3<Double>.zero
    private(set) var peakChange = 0.0
    var rate: Double { last > first ? Double(count - 1) / (last - first) : 0 }

    mutating func append(_ vector: SIMD3<Double>, at time: Double) {
        guard time.isFinite, vector.x.isFinite, vector.y.isFinite, vector.z.isFinite,
              count < 260 else { invalid = true; return }
        if count == 0 { first = time }
        else if time <= last || time - last > 0.25 { invalid = true; return }
        if count > 0 && time - last > 0.06 { resetMovement() }
        last = time
        count += 1
        if time - first < 1.5 {
            restCount += 1
            baseline += (vector - baseline) / Double(restCount)
            restPeak = max(restPeak, length(kind == .rotation ? vector : vector - baseline))
        } else if time - first >= 2 {
            let delta = vector - baseline
            let change = length(delta)
            guard change.isFinite else { invalid = true; return }
            peakChange = max(peakChange, change)
            for axis in 0..<3 { axisChange[axis] = max(axisChange[axis], abs(delta[axis])) }

            // A change in force alone does not show that gravity moved between axes.
            let moving: Bool
            if kind == .acceleration {
                let g = length(vector)
                let rest = length(baseline)
                moving = (0.8...1.2).contains(g) && rest > 0 &&
                    length(vector / g - baseline / rest) >= 0.35
            } else {
                moving = change >= 0.35
            }
            guard moving else { resetMovement(); return }
            if movementStart == nil { movementStart = time }
            consecutive += 1
            if consecutive >= 4, let movementStart {
                longestMovement = max(longestMovement, time - movementStart)
            }
        }
    }

    private mutating func resetMovement() {
        movementStart = nil
        consecutive = 0
    }

    init(kind: MotionKind) { self.kind = kind }

    private func length(_ v: SIMD3<Double>) -> Double { hypot(hypot(v.x, v.y), v.z) }

    // Provisional retry cues only. No calibrated thresholds or hardware verdict.
    var feedback: String {
        guard !invalid, last - first >= 4, (30...50).contains(rate), restCount >= 40 else {
            return "Incomplete readings. Retry the measurement."
        }
        guard restPeak < 0.15, kind == .rotation || (0.8...1.2).contains(length(baseline)) else {
            return "Check the starting position and retry with the phone still."
        }
        if longestMovement < 0.1 && peakChange >= 0.35 {
            return "No sustained motion detected. Retry with a slow, steady turn."
        }
        return longestMovement >= 0.1 ? "Movement recorded. Hardware remains unverified." :
            "Little movement recorded. Retry with a gentle turn."
    }
}
#endif
