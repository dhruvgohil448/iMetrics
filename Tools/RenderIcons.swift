// Run from the repository root on macOS with swift Tools/RenderIcons.swift.
import Foundation
import CoreGraphics
import ImageIO

let folder = URL(fileURLWithPath: "iMetrics/Assets.xcassets/AppIcon.appiconset")
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ hex: Int) -> CGColor {
    CGColor(colorSpace: rgb, components: [16,8,0].map { CGFloat((hex >> $0) & 255) / 255 } + [1])!
}
func render(_ name: String, _ top: Int, _ bottom: Int, _ ink: Int) {
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 4096,
                      space: rgb, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let gradient = CGGradient(colorsSpace: rgb, colors: [color(top), color(bottom)] as CFArray, locations: nil)!
    c.drawLinearGradient(gradient, start: CGPoint(x: 200, y: 1024), end: CGPoint(x: 824, y: 0),
                         options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    // Match BrandHeader's 18-degree tilt and pill proportions.
    c.translateBy(x: 512, y: 512)
    c.rotate(by: -.pi / 10)
    c.scaleBy(x: 24, y: 24)
    c.setFillColor(color(ink))
    for (index, h) in [CGFloat(12), 22, 16, 9].enumerated() {
        let rect = CGRect(x: CGFloat(index * 8) - 14.5, y: -h/2, width: 5, height: h)
        c.addPath(CGPath(roundedRect: rect, cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
        c.fillPath()
    }
    let out = CGImageDestinationCreateWithURL(folder.appendingPathComponent(name + ".png") as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(out, c.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(out))
}
render("AppIcon", 0xDFE6FF, 0x9FAFFC, 0x191824)
render("AppIconDark", 0x29293E, 0x0C0D16, 0xC6D1FF)
render("AppIconTinted", 0x282828, 0x080808, 0xF5F5F5)
