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
    private(set) var peakChange = 0.0
    var rate: Double { last > first ? Double(count - 1) / (last - first) : 0 }

    mutating func append(_ vector: SIMD3<Double>, at time: Double) {
        guard time.isFinite, vector.x.isFinite, vector.y.isFinite, vector.z.isFinite,
              count < 260 else { invalid = true; return }
        if count == 0 { first = time }
        else if time <= last || time - last > 0.25 { invalid = true; return }
        last = time
        count += 1
        if time - first < 1.5 {
            restCount += 1
            baseline += (vector - baseline) / Double(restCount)
            restPeak = max(restPeak, length(kind == .rotation ? vector : vector - baseline))
        } else if time - first >= 2 {
            peakChange = max(peakChange, length(vector - baseline))
        }
    }

    init(kind: MotionKind) { self.kind = kind }

    private func length(_ v: SIMD3<Double>) -> Double { hypot(hypot(v.x, v.y), v.z) }

    // Provisional retry cues only. No calibrated thresholds or hardware verdict.
    var feedback: String {
        guard !invalid, last - first >= 4, rate >= 30, restCount >= 40 else {
            return "Incomplete readings. Retry the measurement."
        }
        guard restPeak < 0.15, kind == .rotation || (0.8...1.2).contains(length(baseline)) else {
            return "Check the starting position and retry with the phone still."
        }
        return peakChange >= 0.35 ? "Movement recorded. Hardware remains unverified." :
            "Little movement recorded. Retry with a gentle turn."
    }
}
#endif
