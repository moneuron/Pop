// Generates the document icon for .torrent files Pop can open: a crisp sheet
// of paper with a folded corner, Pop's lowercase "p" mark (ink stem + Signal
// Coral detached dot), and the format label on a dark charcoal band at the foot.
//
// Every size (16..1024) is drawn natively via NSBitmapImageRep and packed
// directly into a standard 10-slot PNG-chunk .icns container (no iconutil
// dependency). Below 64px the label is omitted so it stays crisp in Finder.
//
// Run: swift scripts/make-doc-icons.swift <output-dir>
import AppKit
import CoreGraphics
import Foundation

struct DocType {
    let iconName: String
    let label: String
}

// Must stay in sync with CFBundleDocumentTypes in scripts/Info.plist.
let types = [
    DocType(iconName: "DocTorrent", label: "TORRENT"),
]

let slots: [(Int, String)] = [
    (16, "icp4"),
    (32, "ic11"),
    (32, "icp5"),
    (64, "ic12"),
    (128, "ic07"),
    (256, "ic13"),
    (256, "ic08"),
    (512, "ic14"),
    (512, "ic09"),
    (1024, "ic10"),
]

let labelThreshold: CGFloat = 64

let cream = NSColor(srgbRed: 0.985, green: 0.982, blue: 0.974, alpha: 1)
let ink = NSColor(srgbRed: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x18 / 255.0, alpha: 1)
let coral = NSColor(srgbRed: 0xF2 / 255.0, green: 0x43 / 255.0, blue: 0x2A / 255.0, alpha: 1)
let paper = NSColor(white: 1.0, alpha: 1)
let edge = NSColor(white: 0.74, alpha: 1)
let flapFill = NSColor(white: 0.88, alpha: 1)

/// Pop's lowercase "p" mark: vertical capsule stem + slightly detached Signal Coral dot.
func drawPopMark(in box: NSRect, ctx: CGContext) {
    let H = box.height
    let sw = H * (52.0 / 240.0)
    let gap = H * (23.0 / 240.0)
    let dotD = H * (134.0 / 240.0)
    let totalW = sw + gap + dotD
    let scale = min(1.0, box.width / totalW)
    let h = H * scale
    let w = sw * scale
    let g = gap * scale
    let d = dotD * scale
    let W = w + g + d

    let originX = box.midX - W / 2.0
    let originY = box.midY - h / 2.0

    let stemRect = CGRect(x: originX, y: originY, width: w, height: h)
    ctx.setFillColor(ink.cgColor)
    ctx.addPath(CGPath(roundedRect: stemRect, cornerWidth: w / 2.0, cornerHeight: w / 2.0, transform: nil))
    ctx.fillPath()

    let dotRect = CGRect(x: originX + w + g, y: originY + h - d, width: d, height: d)
    ctx.setFillColor(coral.cgColor)
    ctx.fillEllipse(in: dotRect)
}

func sheetPaths(_ r: NSRect, fold: CGFloat) -> (body: NSBezierPath, flap: NSBezierPath) {
    let radius = r.width * 0.055
    let body = NSBezierPath()
    body.move(to: NSPoint(x: r.minX + radius, y: r.minY))
    body.line(to: NSPoint(x: r.maxX - radius, y: r.minY))
    body.appendArc(withCenter: NSPoint(x: r.maxX - radius, y: r.minY + radius),
                   radius: radius, startAngle: -90, endAngle: 0)
    body.line(to: NSPoint(x: r.maxX, y: r.maxY - fold))
    body.line(to: NSPoint(x: r.maxX - fold, y: r.maxY))
    body.line(to: NSPoint(x: r.minX + radius, y: r.maxY))
    body.appendArc(withCenter: NSPoint(x: r.minX + radius, y: r.maxY - radius),
                   radius: radius, startAngle: 90, endAngle: 180)
    body.line(to: NSPoint(x: r.minX, y: r.minY + radius))
    body.appendArc(withCenter: NSPoint(x: r.minX + radius, y: r.minY + radius),
                   radius: radius, startAngle: 180, endAngle: 270)
    body.close()

    let flap = NSBezierPath()
    flap.move(to: NSPoint(x: r.maxX - fold, y: r.maxY))
    flap.line(to: NSPoint(x: r.maxX - fold, y: r.maxY - fold))
    flap.line(to: NSPoint(x: r.maxX, y: r.maxY - fold))
    flap.close()
    return (body, flap)
}

func drawLabel(_ text: String, in band: NSRect) {
    let available = band.width * 0.70
    var size = band.height * 0.56
    var attrs: [NSAttributedString.Key: Any] = [:]
    var measured = NSSize.zero
    while size > 4 {
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
        attrs = [.font: font, .foregroundColor: cream, .kern: size * 0.02]
        measured = (text as NSString).size(withAttributes: attrs)
        if measured.width <= available { break }
        size -= 0.5
    }
    let origin = NSPoint(x: band.midX - measured.width / 2,
                         y: band.midY - measured.height / 2)
    (text as NSString).draw(at: origin, withAttributes: attrs)
}

func render(_ type: DocType, size px: Int) -> Data {
    let size = CGFloat(px)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else {
        fputs("no bitmap for \(type.iconName) at \(px)\n", stderr)
        exit(1)
    }
    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let cgCtx = nsCtx.cgContext
    cgCtx.setAllowsAntialiasing(true)
    cgCtx.setShouldAntialias(true)

    let sheet = NSRect(x: size * 0.14, y: size * 0.04, width: size * 0.72, height: size * 0.92)
    let (body, flap) = sheetPaths(sheet, fold: sheet.width * 0.24)

    paper.setFill()
    body.fill()

    let band = NSRect(x: sheet.minX, y: sheet.minY,
                      width: sheet.width, height: sheet.height * 0.27)
    NSGraphicsContext.saveGraphicsState()
    body.addClip()
    ink.setFill()
    band.fill()
    NSGraphicsContext.restoreGraphicsState()

    flapFill.setFill()
    flap.fill()

    edge.setStroke()
    body.lineWidth = max(1, size * 0.008)
    body.stroke()

    let markH = sheet.width * 0.50
    let paperTop = sheet.maxY
    let paperBottom = band.maxY
    drawPopMark(
        in: NSRect(x: sheet.midX - markH / 2,
                   y: (paperBottom + paperTop) / 2 - markH / 2 - size * 0.01,
                   width: markH, height: markH),
        ctx: cgCtx
    )

    if size >= labelThreshold {
        drawLabel(type.label, in: band)
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("render failed for \(type.iconName) at \(px)\n", stderr)
        exit(1)
    }
    return png
}

func appendBE32(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "assets"
try! FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

for type in types {
    var body = Data()
    for (px, ostype) in slots {
        let png = render(type, size: px)
        body.append(contentsOf: ostype.utf8)
        appendBE32(&body, UInt32(8 + png.count))
        body.append(png)
    }
    var icns = Data()
    icns.append(contentsOf: "icns".utf8)
    appendBE32(&icns, UInt32(8 + body.count))
    icns.append(body)
    let outPath = URL(fileURLWithPath: outDir).appendingPathComponent("\(type.iconName).icns").path
    try! icns.write(to: URL(fileURLWithPath: outPath))
    print("doc-icns: \(outPath) (10 sizes)")
}
