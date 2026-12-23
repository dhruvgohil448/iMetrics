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

final class TouchSurface: UIView {
    var sample: ((Set<Int>) -> Void)?
    var changedSize: (() -> Void)?
    private var previous: CGSize?
    private var invalidated = false
    private var visited = Set<Int>()

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !bounds.isEmpty else { return }
        if let previous, previous != bounds.size, !invalidated {
            invalidated = true
            changedSize?()
        }
        previous = bounds.size
    }

    private func collect(_ touches: Set<UITouch>, event: UIEvent?) {
        guard !invalidated else { return }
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
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { collect(touches, event: event) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { changedSize?() }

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
            }
        }
    }
}

struct TouchCanvas: UIViewRepresentable {
    let sample: (Set<Int>) -> Void
    let interrupt: () -> Void

    func makeUIView(context: Context) -> TouchSurface {
        let view = TouchSurface()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = UIColor(Theme.surface)
        view.sample = sample
        view.changedSize = { DispatchQueue.main.async { interrupt() } }
        return view
    }
    func updateUIView(_ uiView: TouchSurface, context: Context) {}
}
#endif
