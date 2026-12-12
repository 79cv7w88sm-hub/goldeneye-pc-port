// Make the app icons from your own art.
// usage: swift make_icon.swift <source image> <out dir> [cropX cropY cropSize]
// Writes <out>/ios/AppIcon*.png (full-bleed squares; iOS rounds them) and
// <out>/mac/icon_1024.png (a macOS tile: rounded, inset, shadowed, so it
// also looks right on macOS 15 and earlier).
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
guard a.count >= 3, let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    FileHandle.standardError.write("usage: make_icon.swift <image> <outdir> [x y size]\n".data(using: .utf8)!); exit(1)
}
let out = URL(fileURLWithPath: a[2])
var crop: CGRect
if a.count >= 6, let x = Double(a[3]), let y = Double(a[4]), let s = Double(a[5]) {
    crop = CGRect(x: x, y: y, width: s, height: s)
} else {
    let s = Double(min(img.width, img.height))
    crop = CGRect(x: (Double(img.width) - s) / 2, y: (Double(img.height) - s) / 2, width: s, height: s)
}
guard let square = img.cropping(to: crop) else { print("bad crop"); exit(1) }
let cs = CGColorSpaceCreateDeviceRGB()

func save(_ i: CGImage, _ url: URL) {
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, i, nil); CGImageDestinationFinalize(d)
}

// iOS: opaque full-bleed squares.
for (name, px) in [("AppIcon60x60@2x", 120), ("AppIcon60x60@3x", 180), ("AppIcon76x76@2x", 152),
                   ("AppIcon83.5x83.5@2x", 167), ("AppIcon1024", 1024)] {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high
    c.draw(square, in: CGRect(x: 0, y: 0, width: px, height: px))
    save(c.makeImage()!, out.appendingPathComponent("ios/\(name).png"))
}

// macOS: Big Sur-style tile, 824 px rounded rect in the 1024 canvas.
let N = 1024
let c = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.interpolationQuality = .high
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let path = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
c.saveGState()
c.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
c.addPath(path); c.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1)); c.fillPath()
c.restoreGState()
c.saveGState(); c.addPath(path); c.clip(); c.draw(square, in: tile); c.restoreGState()
save(c.makeImage()!, out.appendingPathComponent("mac/icon_1024.png"))
print("icons written to \(out.path)")
