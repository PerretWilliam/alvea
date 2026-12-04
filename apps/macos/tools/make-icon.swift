// Renders Icon.icns: honey squircle with a honeycomb kanban (three columns of hexagon cells; filled = cards: 3, 2, 1).
// Usage: swift tools/make-icon.swift [png size] (a size = one preview PNG, icon.png, instead of the iconset)
import AppKit

/// Flat-top hexagon of circumradius r centred on c.
func hex(_ c: NSPoint, _ r: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    for k in 0..<6 {
        let a = CGFloat(k) * .pi / 3
        let v = NSPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        k == 0 ? p.move(to: v) : p.line(to: v)
    }
    p.close(); p.lineJoinStyle = .round
    return p
}

func render(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let box = NSRect(x: s * 0.098, y: s * 0.098, width: s * 0.804, height: s * 0.804)
    let shape = NSBezierPath(roundedRect: box, xRadius: box.width * 0.225, yRadius: box.width * 0.225)
    NSGradient(colors: [NSColor(red: 1.0, green: 0.78, blue: 0.26, alpha: 1), NSColor(red: 0.92, green: 0.43, blue: 0.09, alpha: 1)])!.draw(in: shape, angle: -90)
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    // Texture: a fine honeycomb engraved in the background, and a soft light from the top left.
    let fr = box.width * 0.045, fh = fr * sqrt(3)
    var col = 0
    for x in stride(from: box.minX - fr, through: box.maxX + fr, by: 1.5 * fr) {
        for y in stride(from: box.minY - fh, through: box.maxY + fh, by: fh) {
            let c = hex(NSPoint(x: x, y: y + (col % 2 == 1 ? fh / 2 : 0)), fr * 0.9)
            NSColor(red: 0.55, green: 0.22, blue: 0.0, alpha: 0.07).setStroke(); c.lineWidth = s * 0.004; c.stroke()
        }
        col += 1
    }
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.32), NSColor.white.withAlphaComponent(0)])!
        .draw(in: shape, relativeCenterPosition: NSPoint(x: -0.6, y: 0.75))
    NSGraphicsContext.restoreGraphicsState()
    // Honeycomb: 3 columns of 3 cells, the middle column half a cell lower. Filled cells (cards) from the top: 3, 2, 1.
    let r = box.width * 0.118, h = r * sqrt(3), gap = r * 0.16
    let dx = 1.5 * r + gap * 0.87, dy = h + gap
    let center = NSPoint(x: box.midX, y: box.midY)
    for (i, cards) in [3, 2, 1].enumerated() {
        let x = center.x + CGFloat(i - 1) * dx
        let top = center.y + dy - (i == 1 ? dy / 2 : 0) + dy / 4
        for k in 0..<3 {
            let cell = hex(NSPoint(x: x, y: top - CGFloat(k) * dy), r)
            if k < cards {   // a card: cream wax with a drop shadow and a lit top edge
                NSGraphicsContext.saveGraphicsState()
                let sh = NSShadow(); sh.shadowColor = NSColor(red: 0.45, green: 0.16, blue: 0, alpha: 0.35)
                sh.shadowOffset = NSSize(width: 0, height: -s * 0.008); sh.shadowBlurRadius = s * 0.018; sh.set()
                NSColor.white.setFill(); cell.fill()
                NSGraphicsContext.restoreGraphicsState()
                NSGradient(colors: [NSColor.white, NSColor(red: 1.0, green: 0.93, blue: 0.80, alpha: 1)])!.draw(in: cell, angle: -90)
                NSColor.white.withAlphaComponent(0.8).setStroke(); cell.lineWidth = s * 0.004; cell.stroke()
            } else {   // an empty cell: sunk in, darker inside, light rim
                NSColor(red: 0.6, green: 0.25, blue: 0, alpha: 0.16).setFill(); cell.fill()
                NSColor.white.withAlphaComponent(0.35).setStroke(); cell.lineWidth = s * 0.005; cell.stroke()
            }
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

if CommandLine.arguments.count > 1, let n = Int(CommandLine.arguments[1]) {
    try! render(n).write(to: URL(fileURLWithPath: "icon.png")); exit(0)
}
let dir = "Icon.iconset"
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! render(base).write(to: URL(fileURLWithPath: "\(dir)/icon_\(base)x\(base).png"))
    try! render(base * 2).write(to: URL(fileURLWithPath: "\(dir)/icon_\(base)x\(base)@2x.png"))
}
