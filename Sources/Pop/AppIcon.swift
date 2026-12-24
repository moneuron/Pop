import AppKit
import CoreGraphics

/// App icon in Finder/Applications: dark (Obsidian + Signal Coral dot) by default,
/// or light (Warm Porcelain + Signal Coral dot). Matches `assets/icon/pop-icon-dark.svg`,
/// `assets/icon/pop-icon-light.svg`, and `scripts/make-icon.swift`.
/// In the menu bar the icon always stays a monochrome template.
@MainActor
enum AppIcon {
    static let styleKey = "appIconStyle" // dark | light (default: dark)

    static var isDark: Bool {
        UserDefaults.standard.string(forKey: styleKey) != "light"
    }

    static func apply() {
        NSApplication.shared.applicationIconImage = image(dark: isDark)
    }

    /// Small previews for the settings chips — the real icons, not words.
    static func preview(dark: Bool) -> NSImage {
        let img = image(dark: dark)
        img.size = NSSize(width: 30, height: 30)
        return img
    }

    /// True continuous macOS squircle (n=5 superellipse fitted with 4 symmetric cubic Beziers).
    private static func squirclePath(in rect: CGRect) -> CGPath {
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

    /// Drawn via drawingHandler: redrawn at the target resolution,
    /// no blur on Retina.
    private static func image(dark: Bool) -> NSImage {
        let showDevBadge = Bundle.isDevBuild && !Snapshot.active
        return NSImage(size: NSSize(width: 512, height: 512), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let size = rect.width
            let inset = size * (50.0 / 512.0)
            let plateRect = rect.insetBy(dx: inset, dy: inset)
            let plate = squirclePath(in: plateRect)

            let topCol = dark
                ? CGColor(srgbRed: 0x26 / 255.0, green: 0x26 / 255.0, blue: 0x2C / 255.0, alpha: 1)
                : CGColor(srgbRed: 0xFD / 255.0, green: 0xFC / 255.0, blue: 0xFA / 255.0, alpha: 1)
            let botCol = dark
                ? CGColor(srgbRed: 0x11 / 255.0, green: 0x11 / 255.0, blue: 0x15 / 255.0, alpha: 1)
                : CGColor(srgbRed: 0xEF / 255.0, green: 0xEC / 255.0, blue: 0xE6 / 255.0, alpha: 1)
            let rimCol = dark
                ? CGColor(gray: 1, alpha: 0.18)
                : CGColor(gray: 0, alpha: 0.10)
            let stemCol = dark
                ? CGColor(srgbRed: 0xFA / 255.0, green: 0xFA / 255.0, blue: 0xFC / 255.0, alpha: 1)
                : CGColor(srgbRed: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x18 / 255.0, alpha: 1)
            let dotCol = dark
                ? CGColor(srgbRed: 0xFF / 255.0, green: 0x4E / 255.0, blue: 0x36 / 255.0, alpha: 1)
                : CGColor(srgbRed: 0xF2 / 255.0, green: 0x43 / 255.0, blue: 0x2A / 255.0, alpha: 1)

            // Gradient plate + top sheen + hairline inner rim
            ctx.saveGState()
            ctx.addPath(plate)
            ctx.clip()
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            if let grad = CGGradient(colorsSpace: cs, colors: [topCol, botCol] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(grad,
                                       start: CGPoint(x: plateRect.midX, y: plateRect.maxY),
                                       end: CGPoint(x: plateRect.midX, y: plateRect.minY),
                                       options: [])
            }
            if let sheen = CGGradient(
                colorsSpace: cs,
                colors: [CGColor(gray: 1, alpha: dark ? 0.08 : 0.35), CGColor(gray: 1, alpha: 0)] as CFArray,
                locations: [0, 1]
            ) {
                ctx.drawLinearGradient(sheen,
                                       start: CGPoint(x: plateRect.midX, y: plateRect.maxY),
                                       end: CGPoint(x: plateRect.midX, y: plateRect.midY),
                                       options: [])
            }
            ctx.addPath(plate)
            ctx.setStrokeColor(rimCol)
            ctx.setLineWidth(max(1.2, size * (3.0 / 512.0)))
            ctx.strokePath()
            ctx.restoreGState()

            // Pop lowercase "p" mark: vertical capsule stem + slightly detached Signal Coral dot
            let H = size * (240.0 / 512.0)
            let sw = H * (52.0 / 240.0)
            let gap = H * (23.0 / 240.0)
            let dotD = H * (134.0 / 240.0)
            let totalW = sw + gap + dotD
            let originX = plateRect.midX - totalW / 2.0
            let originY = plateRect.midY - H / 2.0 + H * (-3.5 / 240.0)

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.007), blur: size * 0.016,
                          color: CGColor(gray: 0, alpha: dark ? 0.24 : 0.08))
            let stemRect = CGRect(x: originX, y: originY, width: sw, height: H)
            ctx.setFillColor(stemCol)
            ctx.addPath(CGPath(roundedRect: stemRect, cornerWidth: sw / 2.0, cornerHeight: sw / 2.0, transform: nil))
            ctx.fillPath()

            let dotRect = CGRect(x: originX + sw + gap, y: originY + H - dotD, width: dotD, height: dotD)
            ctx.setFillColor(dotCol)
            ctx.fillEllipse(in: dotRect)
            ctx.restoreGState()

            // Dev build: a "D" badge in the corner so production and dev builds are distinct
            if showDevBadge {
                let badge = NSRect(x: rect.maxX - 190, y: rect.minY + 60, width: 130, height: 130)
                let badgePlate = NSBezierPath(roundedRect: badge, xRadius: 32, yRadius: 32)
                NSColor(red: 0.79, green: 0.62, blue: 0.23, alpha: 1).setFill()
                badgePlate.fill()
                let letter = "D" as NSString
                let font = NSFont.monospacedSystemFont(ofSize: 92, weight: .bold)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font, .foregroundColor: NSColor(white: 0.05, alpha: 1),
                ]
                let letterSize = letter.size(withAttributes: attrs)
                letter.draw(
                    at: NSPoint(x: badge.midX - letterSize.width / 2, y: badge.midY - letterSize.height / 2),
                    withAttributes: attrs
                )
            }
            return true
        }
    }
}
