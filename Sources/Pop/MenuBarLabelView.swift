import AppKit
import SwiftUI
import PopCore

/// Draws Pop's status-bar lowercase "p" mark and its corner badges by hand.
/// The composition (which badges, where) is decided by the pure `IconBadges.compose`;
/// this type renders `IconComposition` onto an 18pt-tall canvas with dynamic
/// left/right clearance so corner badges never collide with the "p" stem or bowl dot.
/// Corner logic: reminder dot top-left, awake/lid dots top-right, VPN dot and
/// torrent arrows bottom-left. Colours use the fixed Apple system palette so
/// they read identically on every user's bar.
@MainActor
enum MenuBarIcon {
    enum Base: Equatable {
        case dial
        case symbol(String)
    }

    // MARK: - Palette (fixed Apple system colours — the documented badge exception)

    static let darkGreen = NSColor(srgbRed: 0x15 / 255.0, green: 0x9E / 255.0, blue: 0x46 / 255.0, alpha: 1)
    static let alertOrange = NSColor.systemOrange

    /// Unified stroke weight for outline badges and torrent arrows.
    private static let stroke: CGFloat = 0.95

    /// Calm template dimensions: 22×18 pt (18pt standard macOS menu bar height).
    static let canvasSize = NSSize(width: 22, height: 18)

    /// Menu-bar lowercase "p" metrics on an exact 0.5pt grid (100% integer pixels at 2x Retina,
    /// 100% open separation between stem and dot even at 1x).
    private static let markHeight: CGFloat = 12.0
    private static let markStemWidth: CGFloat = 2.5
    private static let markGap: CGFloat = 1.5
    private static let markDotDiameter: CGFloat = 6.5
    private static let markWidth: CGFloat = markStemWidth + markGap + markDotDiameter // 10.5pt
    private static let dotDiameter: CGFloat = 4.4

    /// Signature glyph: Pop's geometric lowercase "p" (vertical capsule stem +
    /// slightly detached solid circular dot as the bowl).
    static func drawDial(color: NSColor, in rect: NSRect) {
        let h = rect.height
        let sw = h * (markStemWidth / markHeight)
        let gap = h * (markGap / markHeight)
        let dotD = h * (markDotDiameter / markHeight)
        let totalW = sw + gap + dotD
        let scale = min(1.0, rect.width / totalW)
        let H = h * scale
        let w = sw * scale
        let g = gap * scale
        let d = dotD * scale
        let W = w + g + d

        let originX = rect.midX - W / 2.0
        let originY = rect.midY - H / 2.0

        color.setFill()
        let stemRect = NSRect(x: originX, y: originY, width: w, height: H)
        NSBezierPath(roundedRect: stemRect, xRadius: w / 2.0, yRadius: w / 2.0).fill()

        let dotRect = NSRect(x: originX + w + g, y: originY + H - d, width: d, height: d)
        NSBezierPath(ovalIn: dotRect).fill()
    }

    /// Draws the exact pixel-snapped 18pt menu-bar "p" mark with stem left edge at `stemX`.
    private static func drawMenuBarMark(color: NSColor, stemX: CGFloat, canvasHeight: CGFloat) {
        let originY = (canvasHeight - markHeight) / 2.0 // 3.0pt on 18pt canvas
        color.setFill()
        let stemRect = NSRect(x: stemX, y: originY, width: markStemWidth, height: markHeight)
        NSBezierPath(roundedRect: stemRect, xRadius: markStemWidth / 2.0, yRadius: markStemWidth / 2.0).fill()

        let dotRect = NSRect(
            x: stemX + markStemWidth + markGap,
            y: originY + markHeight - markDotDiameter,
            width: markDotDiameter,
            height: markDotDiameter
        )
        NSBezierPath(ovalIn: dotRect).fill()
    }

    /// Non-production build: "D" in the bottom-left corner so production and dev
    /// builds can be told apart in the menu bar.
    static var isDevBuild: Bool { Bundle.isDevBuild }

    private static let devMarkRect = NSRect(x: 0.9, y: 0.6, width: 3.4, height: 4.4)
    static var devMarkFrame: NSRect { devMarkRect }

    /// Computes dynamic horizontal clearance around the "p" mark so no badge
    /// overlaps the vertical stem or detached bowl dot.
    private static func layout(for c: IconComposition) -> (width: CGFloat, stemX: CGFloat) {
        guard !c.isEmpty else {
            return (canvasSize.width, 6.0)
        }

        let leftRoom: CGFloat
        if c.torrent == .both && c.vpn != nil {
            leftRoom = 12.0
        } else if c.torrent != nil && c.vpn != nil {
            leftRoom = 10.0
        } else if c.torrent == .both {
            leftRoom = 6.8
        } else if c.torrent != nil || c.vpn != nil || c.reminder || c.alert {
            leftRoom = 6.2
        } else {
            leftRoom = 5.75
        }

        let rightRoom: CGFloat
        if c.noSleep && c.lid {
            rightRoom = 9.5
        } else if c.noSleep || c.lid || c.engineTime || c.taskTime {
            rightRoom = 6.3
        } else {
            rightRoom = 5.75
        }

        let width = ceil(leftRoom + markWidth + rightRoom)
        return (width, leftRoom.rounded())
    }

    static func canvasSize(for composition: IconComposition) -> NSSize {
        let (width, _) = layout(for: composition)
        return NSSize(width: width, height: canvasSize.height)
    }

    private static func drawDevMark(color: NSColor) {
        let r = devMarkRect
        let path = NSBezierPath()
        path.lineWidth = 1.1
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: r.minX, y: r.minY))
        path.line(to: NSPoint(x: r.minX, y: r.maxY))
        path.curve(to: NSPoint(x: r.minX, y: r.minY),
                   controlPoint1: NSPoint(x: r.maxX + 1.6, y: r.maxY),
                   controlPoint2: NSPoint(x: r.maxX + 1.6, y: r.minY))
        color.setStroke()
        path.stroke()
    }

    /// Template version for the calm state — macOS tints it to match the bar.
    static let plainDialTemplate = template(markDev: false)
    static let dialTemplate = template(markDev: isDevBuild)

    private static func template(markDev: Bool) -> NSImage {
        let image = NSImage(size: canvasSize)
        image.lockFocus()
        drawMenuBarMark(color: .black, stemX: 6.0, canvasHeight: canvasSize.height)
        if markDev { drawDevMark(color: .black) }
        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    /// The monochrome glyph colour matching the current menu-bar lightness.
    private static func glyphColor(dark: Bool) -> NSColor {
        dark ? .white : NSColor(white: 0, alpha: 0.85)
    }

    private static func currentlyDark() -> Bool {
        NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) != .aqua
    }

    /// Render Pop's "p" (or keyboard-lock symbol) plus every badge in `composition`.
    /// `dark` overrides the auto-detected bar lightness (used by snapshots);
    /// nil = read the live appearance.
    static func compose(_ composition: IconComposition, base: Base = .dial, dark: Bool? = nil, markDev: Bool? = nil) -> NSImage {
        let (width, stemX) = layout(for: composition)
        let size = NSSize(width: width, height: canvasSize.height)
        let image = NSImage(size: size)
        image.lockFocus()
        let dark = dark ?? currentlyDark()
        let glyph = glyphColor(dark: dark)

        switch base {
        case .dial:
            drawMenuBarMark(color: glyph, stemX: stemX, canvasHeight: size.height)
        case .symbol(let name):
            let symbolRect = NSRect(x: stemX - 2.5, y: 1.5, width: 16, height: 15)
            draw(symbol: name, color: glyph, pointSize: 12.5,
                 at: symbolRect, fraction: dark ? 1.0 : 0.85)
        }

        drawBadges(composition, width: width, height: size.height, glyph: glyph)

        // Dev "D" — suppressed under a snapshot render (same rule as AppIcon),
        // and omitted when bottom-left already carries a VPN/torrent badge.
        if markDev ?? (isDevBuild && !Snapshot.active), composition.vpn == nil, composition.torrent == nil {
            drawDevMark(color: glyph.withAlphaComponent(dark ? 0.7 : 0.6))
        }
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    // MARK: - Badge layout

    private static func drawBadges(_ c: IconComposition, width w: CGFloat, height h: CGFloat, glyph: NSColor) {
        let dotD = dotDiameter
        let topY = h - 0.6 - dotD
        let botY: CGFloat = 0.6

        // Top-left: attention "!" and reminder dot
        if c.alert {
            drawBang(color: c.colored ? alertOrange : glyph, atLeft: 1.2, top: h - 1.2)
        }
        if c.reminder {
            let box = NSRect(x: c.alert ? 3.8 : 0.6, y: topY, width: dotD, height: dotD)
            drawReminderDot(box: box, colored: c.colored, glyph: glyph)
        }

        // Bottom-left: torrent arrows + VPN dot
        if let torrent = c.torrent {
            drawTorrent(torrent, glyph: glyph)
        }
        if let vpn = c.vpn {
            let vpnX: CGFloat
            switch c.torrent {
            case .both: vpnX = 6.2
            case .down, .up: vpnX = 4.4
            case nil: vpnX = 0.6
            }
            let box = NSRect(x: vpnX, y: botY, width: dotD, height: dotD)
            drawVPNDot(vpn, box: box, colored: c.colored, glyph: glyph)
        }

        // Top-right: awake dots — yellow (no-sleep) then orange (lid), right-anchored
        // with clean breathing room outside the "p" bowl dot.
        let dots = c.badges.filter { $0.corner == .topRight }
        var dotRight = w - 0.6
        for badge in dots.reversed() {
            let box = NSRect(x: dotRight - dotD, y: topY, width: dotD, height: dotD)
            drawDot(badge, box: box, colored: c.colored, glyph: glyph)
            dotRight -= dotD - 1.3
        }
    }

    // MARK: - Glyphs

    private static func drawDot(_ badge: IconBadge, box: NSRect, colored: Bool, glyph: NSColor) {
        let color: NSColor = colored
            ? (badge == .noSleep ? .systemYellow : .systemOrange)
            : glyph
        let path = NSBezierPath(ovalIn: box)
        if colored || badge.monoFilled {
            color.setFill()
            path.fill()
        } else {
            color.setStroke()
            let ring = NSBezierPath(ovalIn: box.insetBy(dx: stroke / 2, dy: stroke / 2))
            ring.lineWidth = stroke
            ring.stroke()
        }
    }

    private static func drawVPNDot(_ mark: VPNMark, box: NSRect, colored: Bool, glyph: NSColor) {
        let color: NSColor = colored ? (mark == .up ? .systemGreen : .systemOrange) : glyph
        if colored || mark == .up {
            color.setFill()
            NSBezierPath(ovalIn: box).fill()
        } else {
            color.setStroke()
            let ring = NSBezierPath(ovalIn: box.insetBy(dx: stroke / 2, dy: stroke / 2))
            ring.lineWidth = stroke
            ring.stroke()
        }
    }

    private static func drawReminderDot(box: NSRect, colored: Bool, glyph: NSColor) {
        let color: NSColor = colored ? .systemBlue : glyph
        if colored {
            color.setFill()
            NSBezierPath(ovalIn: box).fill()
        } else {
            color.setStroke()
            let ring = NSBezierPath(ovalIn: box.insetBy(dx: stroke / 2, dy: stroke / 2))
            ring.lineWidth = stroke
            ring.stroke()
        }
    }

    private static func drawBang(color: NSColor, atLeft x: CGFloat, top: CGFloat) {
        color.setFill()
        let stemW: CGFloat = 2.0
        let stemH: CGFloat = 3.6
        let stem = NSRect(x: x, y: top - stemH, width: stemW, height: stemH)
        NSBezierPath(roundedRect: stem, xRadius: stemW / 2, yRadius: stemW / 2).fill()
        let dotD = stemW
        NSBezierPath(ovalIn: NSRect(
            x: x, y: top - stemH - dotD - 0.8, width: dotD, height: dotD
        )).fill()
    }

    private static func drawTorrent(_ dir: TorrentArrows, glyph: NSColor) {
        switch dir {
        case .down: drawArrow(down: true, cx: 2.5, glyph: glyph, full: true)
        case .up: drawArrow(down: false, cx: 2.5, glyph: glyph, full: true)
        case .both:
            drawArrow(down: true, cx: 1.8, glyph: glyph, full: false)
            drawArrow(down: false, cx: 4.4, glyph: glyph, full: false)
        }
    }

    private static func drawArrow(down: Bool, cx: CGFloat, glyph: NSColor, full: Bool) {
        glyph.setStroke()
        let bottom: CGFloat = 1.0
        let height: CGFloat = full ? 5.0 : 4.5
        let top = bottom + height
        let head: CGFloat = full ? 1.55 : 1.3
        let shaft = NSBezierPath()
        shaft.move(to: NSPoint(x: cx, y: bottom))
        shaft.line(to: NSPoint(x: cx, y: top))
        shaft.lineWidth = stroke
        shaft.lineCapStyle = .round
        shaft.lineJoinStyle = .round
        shaft.stroke()
        let tipY = down ? bottom : top
        let backY = down ? bottom + head : top - head
        let chev = NSBezierPath()
        chev.move(to: NSPoint(x: cx - head * 0.75, y: backY))
        chev.line(to: NSPoint(x: cx, y: tipY))
        chev.line(to: NSPoint(x: cx + head * 0.75, y: backY))
        chev.lineWidth = stroke
        chev.lineCapStyle = .round
        chev.lineJoinStyle = .round
        chev.stroke()
    }

    private static func draw(
        symbol: String, color: NSColor, pointSize: CGFloat, at rect: NSRect, fraction: CGFloat, weight: NSFont.Weight = .regular
    ) {
        guard let base = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: pointSize, weight: weight))
        else { return }
        let tinted = NSImage(size: base.size)
        tinted.lockFocus()
        base.draw(
            in: NSRect(origin: .zero, size: base.size),
            from: .zero, operation: .sourceOver, fraction: 1.0
        )
        color.set()
        NSRect(origin: .zero, size: base.size).fill(using: .sourceAtop)
        tinted.unlockFocus()

        let scale = min(rect.width / base.size.width, rect.height / base.size.height, 1)
        let drawSize = NSSize(width: base.size.width * scale, height: base.size.height * scale)
        let origin = NSPoint(
            x: rect.midX - drawSize.width / 2,
            y: rect.midY - drawSize.height / 2
        )
        tinted.draw(
            in: NSRect(origin: origin, size: drawSize),
            from: .zero, operation: .sourceOver, fraction: fraction
        )
    }
}
