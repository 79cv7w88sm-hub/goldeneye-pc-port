import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let N = 1024
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
let W = CGFloat(N), center = CGPoint(x: W/2, y: W/2)

// macOS Big Sur-style tile: 824pt rounded rect inset in the 1024 canvas.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

// Drop shadow under the tile.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: c(0, 0, 0, 0.45))
ctx.addPath(tilePath); ctx.setFillColor(c(0.1, 0.1, 0.11)); ctx.fillPath()
ctx.restoreGState()

// Gunmetal vertical gradient fill.
ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
let bg = CGGradient(colorsSpace: cs, colors: [c(0.24, 0.26, 0.29), c(0.07, 0.08, 0.09)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: tile.maxY), end: CGPoint(x: 0, y: tile.minY), options: [])
// Soft green-gold glow behind the lens.
let glow = CGGradient(colorsSpace: cs, colors: [c(0.85, 0.68, 0.28, 0.35), c(0.85, 0.68, 0.28, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: 360, options: [])
// Thin top highlight on the tile edge.
ctx.addPath(tilePath); ctx.setStrokeColor(c(1, 1, 1, 0.10)); ctx.setLineWidth(6); ctx.strokePath()
ctx.restoreGState()

// Scope lens: dark glass disc with a bevelled metal rim.
let R: CGFloat = 300
ctx.setFillColor(c(0.03, 0.04, 0.05, 0.85))
ctx.fillEllipse(in: CGRect(x: center.x - R, y: center.y - R, width: 2*R, height: 2*R))
let gold = c(0.93, 0.76, 0.33), goldDim = c(0.70, 0.54, 0.20)
ctx.setStrokeColor(goldDim); ctx.setLineWidth(26)
ctx.strokeEllipse(in: CGRect(x: center.x - R, y: center.y - R, width: 2*R, height: 2*R))
ctx.setStrokeColor(gold); ctx.setLineWidth(8)
ctx.strokeEllipse(in: CGRect(x: center.x - R + 13, y: center.y - R + 13, width: 2*R - 26, height: 2*R - 26))

// Lens glare (upper-left crescent).
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: center.x - R + 20, y: center.y - R + 20, width: 2*R - 40, height: 2*R - 40)); ctx.clip()
let glare = CGGradient(colorsSpace: cs, colors: [c(1, 1, 1, 0.16), c(1, 1, 1, 0)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(glare, start: CGPoint(x: center.x - 220, y: center.y + 260), end: CGPoint(x: center.x + 40, y: center.y - 20), options: [])
ctx.restoreGState()

// Reticle: crosshair with a gap at the centre, plus range ticks.
ctx.setStrokeColor(gold); ctx.setLineCap(.round)
ctx.setLineWidth(10)
let inner: CGFloat = 46, outer = R - 40
for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] as [(CGFloat, CGFloat)] {
    ctx.move(to: CGPoint(x: center.x + dx*inner, y: center.y + dy*inner))
    ctx.addLine(to: CGPoint(x: center.x + dx*outer, y: center.y + dy*outer))
}
ctx.strokePath()
ctx.setLineWidth(7)
for i in 1...4 {
    let d = inner + CGFloat(i) * 46
    let h: CGFloat = (i % 2 == 0) ? 26 : 16
    for s in [CGFloat(1), -1] {
        ctx.move(to: CGPoint(x: center.x + s*d, y: center.y - h)); ctx.addLine(to: CGPoint(x: center.x + s*d, y: center.y + h))
        ctx.move(to: CGPoint(x: center.x - h, y: center.y + s*d)); ctx.addLine(to: CGPoint(x: center.x + h, y: center.y + s*d))
    }
}
ctx.strokePath()
// Inner ring + red aiming dot.
ctx.setLineWidth(6)
ctx.strokeEllipse(in: CGRect(x: center.x - 120, y: center.y - 120, width: 240, height: 240))
ctx.setFillColor(c(0.92, 0.16, 0.14))
ctx.fillEllipse(in: CGRect(x: center.x - 15, y: center.y - 15, width: 30, height: 30))

let img = ctx.makeImage()!
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, img, nil)
CGImageDestinationFinalize(dest)
print("wrote", url.path)
