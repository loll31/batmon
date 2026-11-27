// Generates app/AppIcon.icns: a battery on a rounded-square macOS-style tile.
//   swift tools/make_icon.swift      (run from the repo root; needs iconutil, part of Xcode CLT)
import AppKit

func drawIcon(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { fatalError() }
    let s = size / 1024.0
    ctx.scaleBy(x: s, y: s)

    // Tile: Big Sur grid (824pt square inset 100pt, corner ~185pt), soft drop shadow.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28,
                  color: NSColor.black.withAlphaComponent(0.35).cgColor)
    ctx.addPath(tilePath)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()
    let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(srgbRed: 0.12, green: 0.16, blue: 0.30, alpha: 1).cgColor,
        NSColor(srgbRed: 0.04, green: 0.06, blue: 0.13, alpha: 1).cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    // Subtle top sheen.
    let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor.white.withAlphaComponent(0.10).cgColor, NSColor.white.withAlphaComponent(0).cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(sheen, startCenter: CGPoint(x: 512, y: 980), startRadius: 0,
                           endCenter: CGPoint(x: 512, y: 980), endRadius: 620, options: [])
    ctx.restoreGState()

    // Battery body (outline) + terminal nub.
    let body = CGRect(x: 222, y: 285, width: 520, height: 300)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 78, cornerHeight: 78, transform: nil)
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.92).cgColor)
    ctx.setLineWidth(34)
    ctx.strokePath()
    ctx.restoreGState()

    let nub = CGPath(roundedRect: CGRect(x: 768, y: 373, width: 50, height: 124),
                     cornerWidth: 25, cornerHeight: 25, transform: nil)
    ctx.addPath(nub)
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
    ctx.fillPath()

    // Charge level (~75%) with a green gradient and glow.
    let inner = body.insetBy(dx: 44, dy: 44)
    let fill = CGRect(x: inner.minX, y: inner.minY, width: inner.width * 0.76, height: inner.height)
    let fillPath = CGPath(roundedRect: fill, cornerWidth: 38, cornerHeight: 38, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 40,
                  color: NSColor(srgbRed: 0.20, green: 0.95, blue: 0.45, alpha: 0.55).cgColor)
    ctx.addPath(fillPath)
    ctx.setFillColor(NSColor(srgbRed: 0.20, green: 0.85, blue: 0.40, alpha: 1).cgColor)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(fillPath)
    ctx.clip()
    let green = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(srgbRed: 0.45, green: 1.00, blue: 0.55, alpha: 1).cgColor,
        NSColor(srgbRed: 0.10, green: 0.72, blue: 0.32, alpha: 1).cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(green, start: CGPoint(x: 0, y: fill.maxY), end: CGPoint(x: 0, y: fill.minY), options: [])
    ctx.restoreGState()

    // Lightning bolt, centred on the battery body, with a dark outline so it reads over the fill.
    let cx = body.midX, cy = body.midY
    let bolt = CGMutablePath()
    let pts: [CGPoint] = [
        CGPoint(x: 22, y: 108), CGPoint(x: -52, y: -9), CGPoint(x: -4, y: -9),
        CGPoint(x: -22, y: -108), CGPoint(x: 52, y: 13), CGPoint(x: 4, y: 13),
    ]
    bolt.addLines(between: pts.map { CGPoint(x: cx + $0.x, y: cy + $0.y) })
    bolt.closeSubpath()
    ctx.saveGState()
    ctx.addPath(bolt)
    ctx.setLineJoin(.round)
    ctx.setLineWidth(20)
    ctx.setStrokeColor(NSColor(srgbRed: 0.05, green: 0.08, blue: 0.16, alpha: 1).cgColor)
    ctx.strokePath()
    ctx.addPath(bolt)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Wireless arcs above the battery: Batmon monitors wireless devices.
    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineWidth(30)
    for (i, r) in [70.0, 135.0].enumerated() {
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(i == 0 ? 0.85 : 0.55).cgColor)
        ctx.addArc(center: CGPoint(x: 512, y: 640), radius: r,
                   startAngle: .pi * 0.28, endAngle: .pi * 0.72, clockwise: false)
        ctx.strokePath()
    }
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.9).cgColor)
    ctx.fillEllipse(in: CGRect(x: 512 - 18, y: 640 + 14, width: 36, height: 36))
    ctx.restoreGState()

    img.unlockFocus()
    return img
}

func png(_ img: NSImage, px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: px, height: px)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: iconset)
try! fm.createDirectory(at: iconset, withIntermediateDirectories: true)
let master = drawIcon(size: 1024)
for base in [16, 32, 128, 256, 512] {
    try! png(master, px: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! png(master, px: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", "app/AppIcon.icns"]
try! p.run(); p.waitUntilExit()
try! png(master, px: 1024).write(to: URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/dev/null"))
print(p.terminationStatus == 0 ? "wrote app/AppIcon.icns" : "iconutil failed")
