import SwiftUI

// Original line illustrations in a 112-point square, independent of diagnostic input.
struct Sketch: View {
    enum Subject { case quick, full, safe, archive }
    let subject: Subject

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 112, y: size.height / 112)
            let ink = Color(red: 0.12, green: 0.11, blue: 0.15)
            func paint(_ path: Path, _ fill: Color? = nil, _ width: CGFloat = 1.7) {
                if let fill { context.fill(path, with: .color(fill)) }
                context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r)), with: .color(color))
            }
            func lines(_ pairs: [CGPoint]) {
                var path = Path()
                path.addLines(pairs)
                paint(path)
            }
            func sparkle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: x, y: y-r))
                for offset in [CGPoint(x: r*0.75,y: 0), CGPoint(x: 0,y: r), CGPoint(x: -r*0.75,y: 0), CGPoint(x: 0,y: -r)] {
                    p.addQuadCurve(to: CGPoint(x: x+offset.x, y: y+offset.y), control: CGPoint(x: x, y: y))
                }
                paint(p, .white, 1.3)
            }
            func phone() {
                paint(Path(roundedRect: CGRect(x: 27, y: 23, width: 48, height: 89), cornerRadius: 10), ink)
                paint(Path(roundedRect: CGRect(x: 31, y: 22, width: 48, height: 89), cornerRadius: 10), .white)
                paint(Path(roundedRect: CGRect(x: 48, y: 27, width: 14, height: 3), cornerRadius: 2), ink)
                lines([.init(x: 45, y: 105), .init(x: 65, y: 105)])
            }
            let sun = Color(red: 1, green: 0.77, blue: 0.31)
            let blush = Color(red: 1, green: 0.62, blue: 0.48)
            let leaf = Color(red: 0.55, green: 0.74, blue: 0.64)
            let blue = Color(red: 0.58, green: 0.67, blue: 0.98)
            switch subject {
            case .quick:
                sparkle(17, 36, 10)
                sparkle(79, 16, 7)
                context.translateBy(x: 17, y: -8)
                context.rotate(by: .degrees(13))
                phone()
                var flash = Path()
                flash.addLines([.init(x: 59,y: 42),.init(x: 40,y: 69),.init(x: 53,y: 69),
                                .init(x: 49,y: 88),.init(x: 69,y: 59),.init(x: 56,y: 59)])
                flash.closeSubpath()
                paint(flash, sun)
            case .full:
                sparkle(88, 21, 10)
                context.translateBy(x: -5, y: 6)
                context.rotate(by: .degrees(-9))
                phone()
                for i in 0..<3 {
                    lines([.init(x: 40,y: CGFloat(43+i*8)),.init(x: 61,y: CGFloat(43+i*8))])
                }
                lines([.init(x: 81,y: 80),.init(x: 98,y: 102)])
                var handle = Path()
                handle.addLines([.init(x: 84,y: 84),.init(x: 99,y: 103)])
                context.stroke(handle, with: .color(ink), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                paint(Path(ellipseIn: CGRect(x: 44,y: 42,width: 47,height: 47)), blue)
                paint(Path(ellipseIn: CGRect(x: 48,y: 46,width: 39,height: 39)), .white)
                dot(68, 66, 9, blush)
                lines([.init(x: 50,y: 66),.init(x: 60,y: 66),.init(x: 65,y: 59),.init(x: 71,y: 73),.init(x: 76,y: 66),.init(x: 86,y: 66)])
            case .safe:
                sparkle(14, 56, 8)
                sparkle(91, 29, 11)
                var shield = Path()
                shield.move(to: .init(x: 53,y: 20))
                shield.addQuadCurve(to: .init(x: 85,y: 34), control: .init(x: 70,y: 33))
                shield.addQuadCurve(to: .init(x: 53,y: 100), control: .init(x: 87,y: 82))
                shield.addQuadCurve(to: .init(x: 21,y: 34), control: .init(x: 19,y: 82))
                shield.addQuadCurve(to: .init(x: 53,y: 20), control: .init(x: 37,y: 33))
                paint(shield, .white)
                dot(53, 58, 17, blush)
                lines([.init(x: 53,y: 47),.init(x: 53,y: 60)])
                dot(53, 67, 2, ink)
            case .archive:
                sparkle(25, 24, 9)
                context.translateBy(x: 5, y: -7)
                context.rotate(by: .degrees(10))
                paint(Path(roundedRect: CGRect(x: 32,y: 22,width: 62,height: 76), cornerRadius: 8), .white)
                for i in 0..<3 {
                    lines([.init(x: 45,y: CGFloat(35+i*8)),.init(x: 78,y: CGFloat(35+i*8))])
                }
                var folder = Path()
                folder.addLines([.init(x: 23,y: 104),.init(x: 16,y: 53),.init(x: 45,y: 53),.init(x: 54,y: 62),.init(x: 100,y: 62),.init(x: 94,y: 104)])
                folder.closeSubpath()
                paint(folder, leaf)
                paint(Path(roundedRect: CGRect(x: 30,y: 70,width: 24,height: 9), cornerRadius: 3), .white)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
