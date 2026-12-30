#if DEBUG
import SwiftUI

struct TouchGrid {
    static let cells = Set(0..<112)

    static func index(_ point: CGPoint, in bounds: CGRect) -> Int? {
        guard bounds.width > 0, bounds.height > 0, bounds.contains(point) else { return nil }
        let x = Int((point.x - bounds.minX) * 8 / bounds.width)
        let y = Int((point.y - bounds.minY) * 14 / bounds.height)
        guard x < 8, y < 14 else { return nil }
        return y * 8 + x
    }
}

// Track identities within a single contact sequence. Only aggregates leave the canvas.
struct PinchTracker<ID: Hashable> {
    private var points: [ID: CGPoint] = [:]
    private var initialDistance: CGFloat?
    private var contracted = false
    private var invalid = false
    private(set) var observation = PinchObservation()

    mutating func update(_ samples: [ID: CGPoint], ending: Bool, in bounds: CGRect) {
        if !ending && contracted && points.count == 1 && samples.keys.contains(where: { points[$0] == nil }) {
            invalid = true
        }
        for (id, point) in samples {
            if !bounds.contains(point) { invalid = true }
            points[id] = point
        }
        observation.peak = max(observation.peak, points.values.filter { bounds.contains($0) }.count)
        if points.count > 2 { invalid = true }
        if points.count == 2 && !invalid {
            let pair = Array(points.values)
            let distance = hypot(pair[0].x - pair[1].x, pair[0].y - pair[1].y)
            // Provisional gesture thresholds in points, never a hardware verdict.
            if let initialDistance {
                if distance <= initialDistance * 0.7 { contracted = true }
            } else if distance >= 60 {
                initialDistance = distance
            }
        }
        guard ending else { return }
        for id in samples.keys { points[id] = nil }
        if points.isEmpty {
            if contracted && !invalid { observation.releasedPinch = true }
            initialDistance = nil
            contracted = false
            invalid = false
        } else if initialDistance != nil {
            initialDistance = nil
        }
    }
}

final class TouchSurface: UIView {
    var retryGaps = Set<Int>()
    private var tracker = PinchTracker<ObjectIdentifier>()
    var onPinch: ((PinchObservation) -> Void)?
    var sample: ((Set<Int>) -> Void)?
    var changedSize: (() -> Void)?
    private var previous: CGSize?
    private var invalidated = false
    private var visited = Set<Int>()

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !bounds.isEmpty else { return }
        if let previous, previous != bounds.size, !invalidated {
            invalidateCapture()
        }
        previous = bounds.size
    }

    private func invalidateCapture() {
        guard !invalidated else { return }
        invalidated = true
        changedSize?()
    }

    private func collect(_ touches: Set<UITouch>, event: UIEvent?, ending: Bool = false) {
        guard !invalidated else { return }
        if let onPinch {
            let direct = touches.filter { $0.type == .direct }
            if !direct.isEmpty {
                let samples = Dictionary(uniqueKeysWithValues: direct.map { (ObjectIdentifier($0), $0.location(in: self)) })
                let previous = tracker.observation
                tracker.update(samples, ending: ending, in: bounds)
                if tracker.observation != previous { onPinch(tracker.observation) }
            }
        }
        let before = visited.count
        for touch in touches where touch.type == .direct {
            for point in event?.coalescedTouches(for: touch) ?? [touch] {
                if let cell = TouchGrid.index(point.location(in: self), in: bounds) {
                    visited.insert(cell)
                }
            }
        }
        if visited.count != before {
            setNeedsDisplay()
            sample?(visited)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { collect(touches, event: event) }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { collect(touches, event: event) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { collect(touches, event: event, ending: true) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { invalidateCapture() }

    override func draw(_ rect: CGRect) {
        let w = bounds.width / 8, h = bounds.height / 14
        for cell in TouchGrid.cells {
            let frame = CGRect(x: CGFloat(cell % 8) * w, y: CGFloat(cell / 8) * h, width: w, height: h)
            let path = UIBezierPath(roundedRect: frame.insetBy(dx: 1, dy: 1), cornerRadius: 4)
            if visited.contains(cell) {
                UIColor(Theme.accent).setFill()
                path.fill()
            } else {
                UIColor.label.setStroke()
                path.stroke()
                if retryGaps.contains(cell) {
                    let radius = min(w, h) * 0.13
                    UIColor.label.setFill()
                    UIBezierPath(arcCenter: CGPoint(x: frame.midX, y: frame.midY),
                                 radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()
                }
            }
        }
    }
}

struct TouchCanvas: UIViewRepresentable {
    let retryGaps: Set<Int>
    let onPinch: ((PinchObservation) -> Void)?
    let sample: (Set<Int>) -> Void
    let interrupt: () -> Void

    func makeUIView(context: Context) -> TouchSurface {
        let view = TouchSurface()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = UIColor(Theme.surface)
        view.retryGaps = retryGaps
        view.onPinch = onPinch
        view.sample = sample
        view.changedSize = { DispatchQueue.main.async { interrupt() } }
        return view
    }
    func updateUIView(_ uiView: TouchSurface, context: Context) {}
}
#endif
