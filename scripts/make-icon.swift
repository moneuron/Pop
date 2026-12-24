// Generates Pop's macOS app icon (dark obsidian squircle + crisp white stem +
// Signal Coral #FF4E36 detached dot by default, matching assets/icon/pop-icon-dark.svg
// and Sources/Pop/AppIcon.swift).
//
// Usage:
//   swift scripts/make-icon.swift --icns assets/AppIcon.icns [--style dark|light|accent]
//   swift scripts/make-icon.swift out.png [size] [--style dark|light|accent]
//
// Every icon size (16..1024) is drawn natively into an explicit NSBitmapImageRep
// (avoiding Retina NSImage.lockFocus scaling bugs) and packed directly into a
// standard 10-slot PNG-chunk macOS .icns container (no iconutil dependency).
import AppKit
import CoreGraphics
import Foundation

struct IconStyle {
    let id: String
    let plateTop: (CGFloat, CGFloat, CGFloat)
    let plateBot: (CGFloat, CGFloat, CGFloat)
    let sheenAlpha: CGFloat
    let innerRim: (CGFloat, CGFloat, CGFloat, CGFloat)
    let stem: (CGFloat, CGFloat, CGFloat)
    let dot: (CGFloat, CGFloat, CGFloat)
    let markShadowAlpha: CGFloat

    static let dark = IconStyle(
        id: "dark",
        plateTop: (0x26 / 255.0, 0x26 / 255.0, 0x2C / 255.0),
        plateBot: (0x11 / 255.0, 0x11 / 255.0, 0x15 / 255.0),
        sheenAlpha: 0.08,
        innerRim: (1, 1, 1, 0.18),
        stem: (0xFA / 255.0, 0xFA / 255.0, 0xFC / 255.0),
        dot: (0xFF / 255.0, 0x4E / 255.0, 0x36 / 255.0),
        markShadowAlpha: 0.24
    )

    static let light = IconStyle(
        id: "light",
        plateTop: (0xFD / 255.0, 0xFC / 255.0, 0xFA / 255.0),
        plateBot: (0xEF / 255.0, 0xEC / 255.0, 0xE6 / 255.0),
        sheenAlpha: 0.35,
        innerRim: (0, 0, 0, 0.10),
        stem: (0x14 / 255.0, 0x14 / 255.0, 0x18 / 255.0),
        dot: (0xF2 / 255.0, 0x43 / 255.0, 0x2A / 255.0),
        markShadowAlpha: 0.08
    )

    static let accent = IconStyle(
        id: "accent",
        plateTop: (0xFF / 255.0, 0x5E / 255.0, 0x42 / 255.0),
        plateBot: (0xE6 / 255.0, 0x38 / 255.0, 0x24 / 255.0),
        sheenAlpha: 0.08,
        innerRim: (1, 1, 1, 0.24),
        stem: (1, 1, 1),
        dot: (1, 1, 1),
        markShadowAlpha: 0.18
    )

    static func named(_ raw: String) -> IconStyle {
        switch raw.lowercased() {
        case "light": return .light
        case "accent": return .accent
        default: return .dark
        }
    }
}

/// True continuous macOS squircle (n=5 superellipse fitted with 4 symmetric cubic Beziers).
func macOSSquirclePath(in rect: CGRect) -> CGPath {
    let s = rect.width * 0.35
    let c = rect.width * 0.055
    let minX = rect.minX, maxX = rect.maxX
    let minY = rect.minY, maxY = rect.maxY

    let p = CGMutablePath()
    p.move(to: CGPoint(x: minX + s, y: maxY))
    p.addLine(to: CGPoint(x: maxX - s, y: maxY))
    p.addCurve(to: CGPoint(x: maxX, y: maxY - s),
               control1: CGPoint(x: maxX - c, y: maxY),
               control2: CGPoint(x: maxX, y: maxY - c))
    p.addLine(to: CGPoint(x: maxX, y: minY + s))
    p.addCurve(to: CGPoint(x: maxX - s, y: minY),
               control1: CGPoint(x: maxX, y: minY + c),
               control2: CGPoint(x: maxX - c, y: minY))
    p.addLine(to: CGPoint(x: minX + s, y: minY))
    p.addCurve(to: CGPoint(x: minX, y: minY + s),
               control1: CGPoint(x: minX + c, y: minY),
               control2: CGPoint(x: minX, y: minY + c))
    p.addLine(to: CGPoint(x: minX, y: maxY - s))
    p.addCurve(to: CGPoint(x: minX + s, y: maxY),
               control1: CGPoint(x: minX, y: maxY - c),
               control2: CGPoint(x: minX + c, y: maxY))
    p.closeSubpath()
    return p
}

func renderPNG(size px: Int, style: IconStyle) -> Data {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else {
        fputs("bitmap allocation failed for \(px)px\n", stderr)
        exit(1)
    }

    let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let size = CGFloat(px)
    let inset = size * (50.0 / 512.0)
    let plateRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let plate = macOSSquirclePath(in: plateRect)

    if px >= 24 {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.010), blur: size * 0.020,
                      color: CGColor(gray: 0, alpha: 0.20))
        ctx.setFillColor(CGColor(srgbRed: style.plateBot.0, green: style.plateBot.1, blue: style.plateBot.2, alpha: 1))
        ctx.addPath(plate)
        ctx.fillPath()
        ctx.restoreGState()
    }

    ctx.saveGState()
    ctx.addPath(plate)
    ctx.clip()
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let plateGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(srgbRed: style.plateTop.0, green: style.plateTop.1, blue: style.plateTop.2, alpha: 1),
            CGColor(srgbRed: style.plateBot.0, green: style.plateBot.1, blue: style.plateBot.2, alpha: 1),
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(plateGrad,
                           start: CGPoint(x: plateRect.midX, y: plateRect.maxY),
                           end: CGPoint(x: plateRect.midX, y: plateRect.minY),
                           options: [])

    let sheenGrad = CGGradient(
        colorsSpace: cs,
        colors: [CGColor(gray: 1, alpha: style.sheenAlpha), CGColor(gray: 1, alpha: 0)] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(sheenGrad,
                           start: CGPoint(x: plateRect.midX, y: plateRect.maxY),
                           end: CGPoint(x: plateRect.midX, y: plateRect.midY),
                           options: [])

    ctx.addPath(plate)
    ctx.setStrokeColor(CGColor(srgbRed: style.innerRim.0, green: style.innerRim.1, blue: style.innerRim.2, alpha: style.innerRim.3))
    ctx.setLineWidth(max(1.2, size * (3.0 / 512.0)))
    ctx.strokePath()
    ctx.restoreGState()

    // Pop lowercase "p" mark: vertical capsule stem + slightly detached solid dot bowl
    let H = size * (240.0 / 512.0)
    let isTiny = px <= 24
    let sw = H * (isTiny ? 2.5 / 12.0 : 52.0 / 240.0)
    let gap = H * (isTiny ? 1.5 / 12.0 : 23.0 / 240.0)
    let dotD = H * (isTiny ? 6.5 / 12.0 : 134.0 / 240.0)
    let totalW = sw + gap + dotD
    let yShift = isTiny ? 0 : H * (-3.5 / 240.0)

    let originX = plateRect.midX - totalW / 2.0
    let originY = plateRect.midY - H / 2.0 + yShift

    ctx.saveGState()
    if style.markShadowAlpha > 0 && px >= 32 {
        ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.007), blur: size * 0.016,
                      color: CGColor(gray: 0, alpha: style.markShadowAlpha))
    }
    let stemRect = CGRect(x: originX, y: originY, width: sw, height: H)
    ctx.setFillColor(CGColor(srgbRed: style.stem.0, green: style.stem.1, blue: style.stem.2, alpha: 1))
    ctx.addPath(CGPath(roundedRect: stemRect, cornerWidth: sw / 2.0, cornerHeight: sw / 2.0, transform: nil))
    ctx.fillPath()

    let dotRect = CGRect(x: originX + sw + gap, y: originY + H - dotD, width: dotD, height: dotD)
    ctx.setFillColor(CGColor(srgbRed: style.dot.0, green: style.dot.1, blue: style.dot.2, alpha: 1))
    ctx.fillEllipse(in: dotRect)
    ctx.restoreGState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("png encoding failed for \(px)px\n", stderr)
        exit(1)
    }
    return png
}

func appendBE32(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

func writeICNS(to outPath: String, style: IconStyle) {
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
    var body = Data()
    for (px, ostype) in slots {
        let png = renderPNG(size: px, style: style)
        body.append(contentsOf: ostype.utf8)
        appendBE32(&body, UInt32(8 + png.count))
        body.append(png)
    }
    var icns = Data()
    icns.append(contentsOf: "icns".utf8)
    appendBE32(&icns, UInt32(8 + body.count))
    icns.append(body)
    try! icns.write(to: URL(fileURLWithPath: outPath))
    print("icns: \(outPath) (\(style.id), 10 sizes)")
}

// Parse CLI arguments
var args = Array(CommandLine.arguments.dropFirst())
var style = IconStyle.dark
if let si = args.firstIndex(of: "--style"), si + 1 < args.count {
    style = IconStyle.named(args[si + 1])
    args.removeSubrange(si...(si + 1))
}

if let ii = args.firstIndex(of: "--icns"), ii + 1 < args.count {
    writeICNS(to: args[ii + 1], style: style)
} else {
    let outPath = args.first ?? "icon.png"
    let size = args.count > 1 ? (Int(args[1]) ?? 1024) : 1024
    let png = renderPNG(size: size, style: style)
    try! png.write(to: URL(fileURLWithPath: outPath))
    print("icon: \(outPath) \(size)px (\(style.id))")
}
