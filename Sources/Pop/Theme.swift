import AppKit
import SwiftUI

enum Theme {
    static let themeKey = "appTheme" // auto | dark | light
    /// Transparent margin a floating card's window keeps around it.
    static let floatingShadowRoom: CGFloat = 28
    /// Kept up to date by the system theme change observer.
    static var systemDark = true

    /// Set only while a view inside a `\.themeDark` subtree builds its body (see `ThemeScope`).
    private(set) static var scopedDark: Bool?

    static func scoped<V>(_ dark: Bool?, _ build: () -> V) -> V {
        guard let dark else { return build() }
        let outer = scopedDark
        scopedDark = dark
        defer { scopedDark = outer }
        return build()
    }

    static var isDark: Bool {
        if let scopedDark { return scopedDark }
        switch UserDefaults.standard.string(forKey: themeKey) ?? "auto" {
        case "dark": return true
        case "light": return false
        default: return systemDark
        }
    }

    // MARK: - Single Brand Accent: Signal Coral

    /// Pop's signature accent color — Signal Coral, matching the logo dot.
    static var accent: Color {
        isDark
            ? Color(red: 1.0, green: 0x4E / 255.0, blue: 0x36 / 255.0)    // #FF4E36
            : Color(red: 0xE8 / 255.0, green: 0x41 / 255.0, blue: 0x2A / 255.0) // #E8412A
    }

    /// Subtle Signal Coral tint for active pills, badges, and selected states.
    static var accentSoft: Color {
        accent.opacity(isDark ? 0.16 : 0.11)
    }

    /// Crisp border tint for Signal Coral surfaces.
    static var accentBorder: Color {
        accent.opacity(isDark ? 0.42 : 0.34)
    }

    /// Foreground ink on solid Signal Coral fills.
    static let onAccent: Color = .white

    // MARK: - Native macOS Surfaces (No grain, no decoration)

    static var background: Color {
        isDark
            ? Color(red: 0x1C / 255.0, green: 0x1C / 255.0, blue: 0x1E / 255.0)
            : Color(red: 0xF6 / 255.0, green: 0xF6 / 255.0, blue: 0xF8 / 255.0)
    }

    /// Elevated card surface (torrent rows, expanded task card, settings group).
    static var cardBg: Color {
        isDark
            ? Color.white.opacity(0.055)
            : Color.white
    }

    static var rowBg: Color {
        isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.035)
    }

    static var fieldBg: Color {
        isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.055)
    }

    static var chipBg: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.065)
    }

    static var hoverBg: Color {
        isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.055)
    }

    static var switchOffBg: Color {
        isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.16)
    }

    /// Crisp 1px native macOS hairline separator.
    static var divider: Color {
        Color(nsColor: .separatorColor)
    }

    /// Subtle control border.
    static var controlStroke: Color {
        isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.14)
    }

    /// Clean native panel surface — no grain texture or decorative overlay.
    static var panelBackground: some View {
        background
    }

    // MARK: - Typography Ink

    static var textPrimary: Color {
        isDark ? Color.white.opacity(0.92) : Color.black.opacity(0.88)
    }

    static var textSecondary: Color {
        isDark ? Color.white.opacity(0.62) : Color.black.opacity(0.58)
    }

    static var textTertiary: Color {
        isDark ? Color.white.opacity(0.42) : Color.black.opacity(0.42)
    }

    static var docText: Color {
        isDark ? Color.white.opacity(0.72) : Color.black.opacity(0.68)
    }

    static var listText: Color {
        isDark ? Color.white.opacity(0.88) : Color.black.opacity(0.85)
    }

    static var disabledForeground: Color { Color(white: isDark ? 0.34 : 0.62) }
    static var disabledTrack: Color { Color(white: isDark ? 0.14 : 0.88) }
    static var disabledFill: Color { Color(white: isDark ? 0.24 : 0.74) }
    static var disabledSurface: Color { Color(white: isDark ? 0.09 : 0.93) }
    static var disabledStroke: Color { Color(white: isDark ? 0.16 : 0.84) }

    static func sliderThumb(dimmed: Bool) -> Color {
        Color(white: isDark ? (dimmed ? 0.46 : 0.96) : (dimmed ? 0.56 : 0.20))
    }

    // MARK: - Semantic Error & Warning Tones (Harmonious with Signal Coral)

    static var error: Color {
        isDark
            ? Color(red: 1.0, green: 0x5B / 255.0, blue: 0x49 / 255.0)
            : Color(red: 0xC9 / 255.0, green: 0x2A / 255.0, blue: 0x1D / 255.0)
    }

    static var errorBg: Color {
        error.opacity(isDark ? 0.15 : 0.08)
    }

    static var warning: Color {
        isDark
            ? Color(red: 1.0, green: 0x7A / 255.0, blue: 0x45 / 255.0)
            : Color(red: 0xBD / 255.0, green: 0x47 / 255.0, blue: 0x15 / 255.0)
    }

    static var warningBg: Color {
        warning.opacity(isDark ? 0.15 : 0.09)
    }

    // Primary button fills (Signal Coral CTA)
    static var playBg: Color { accent }
    static var playFg: Color { onAccent }

    // MARK: - Native System Typography (SF Pro + Monospaced Digits)

    enum TextRole {
        case micro    // 10 — dense metadata, badges, fine print
        case caption  // 11 — hints, secondary status, section headers
        case callout  // 12 — compact controls, pills, descriptions
        case body     // 13 — default macOS reading & row text
        case title    // 14 — sheet titles, emphasized headers
        case display  // 16 — overlay / major headings

        var size: CGFloat {
            switch self {
            case .micro: 10
            case .caption: 11
            case .callout: 12
            case .body: 13
            case .title: 14
            case .display: 16
            }
        }
    }

    /// Standard native system font (SF Pro).
    static func font(_ role: TextRole, weight: Font.Weight = .regular) -> Font {
        .system(size: role.size, weight: weight)
    }

    /// System font at an explicit point size.
    static func system(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// System font with monospaced digits for timers, speeds, percentages, and clocks.
    static func digits(_ role: TextRole, weight: Font.Weight = .medium) -> Font {
        .system(size: role.size, weight: weight).monospacedDigit()
    }

    static func digits(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }

    // MARK: - Native-Styled Compact Toggle Switch

    struct MiniSwitch: ThemeScoped {
        @Binding var isOn: Bool
        var tint: Color? = nil

        var scopedBody: some View {
            let activeTint = tint ?? Theme.accent
            Button {
                isOn.toggle()
            } label: {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? activeTint : Theme.switchOffBg)
                        .frame(width: 30, height: 17)
                    Circle()
                        .fill(.white)
                        .frame(width: 13, height: 13)
                        .padding(2)
                        .shadow(color: .black.opacity(0.22), radius: 1, y: 0.5)
                }
                .animation(.easeOut(duration: 0.14), value: isOn)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .handCursor()
        }
    }

    // MARK: - Hover Modifiers

    struct HoverHighlight: ViewModifier {
        @Environment(\.isEnabled) private var controlsEnabled
        var cornerRadius: CGFloat = 6
        var bleed: CGFloat = 0
        @State private var hovering = false

        func body(content: Content) -> some View {
            ThemeScope {
                content
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .fill(hovering && controlsEnabled ? Theme.hoverBg : .clear)
                            .padding(.horizontal, -bleed)
                    )
                    .animation(.easeOut(duration: 0.12), value: hovering)
                    .onHover { inside in hovering = inside }
                    .handCursor()
            }
        }
    }

    struct HoverDim: ViewModifier {
        @State private var hovering = false

        func body(content: Content) -> some View {
            content
                .opacity(hovering ? 0.7 : 1)
                .animation(.easeOut(duration: 0.12), value: hovering)
                .onHover { inside in hovering = inside }
                .handCursor()
        }
    }
}

extension View {
    func hoverHighlight(_ cornerRadius: CGFloat = 6, bleed: CGFloat = 0) -> some View {
        modifier(Theme.HoverHighlight(cornerRadius: cornerRadius, bleed: bleed))
    }

    func hoverDim() -> some View {
        modifier(Theme.HoverDim())
    }
}

/// Crisp 1px native macOS horizontal hairline.
struct NativeHairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.divider)
            .frame(height: 1)
    }
}

/// WORKAROUND: a cursor rect counts only for the view the pointer hits, and this
/// one is hit by nothing so the clicks reach the button — the rect never showed
/// the hand and the hosting view kept the arrow.
struct HandCursorArea: NSViewRepresentable {
    @Environment(\.isEnabled) private var isEnabled

    final class Area: NSView {
        struct PointerState {
            let windowVisible: Bool
            let frontWindowNumber: Int
            let location: NSPoint
        }

        private var area: NSTrackingArea?
        private var refreshPending = false
        var isEnabled = true
        var pointerState: (NSWindow) -> PointerState = { window in
            let location = NSEvent.mouseLocation
            return PointerState(windowVisible: window.isVisible,
                frontWindowNumber: NSWindow.windowNumber(at: location, belowWindowWithWindowNumber: 0),
                location: location)
        }
        var setCursor: (NSCursor) -> Void = { $0.set() }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let fresh = NSTrackingArea(
                rect: bounds,
                options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate,
                          .activeAlways, .inVisibleRect],
                owner: self
            )
            addTrackingArea(fresh)
            area = fresh
            refreshCursor()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            refreshCursor()
        }

        func recheck() {
            guard let window, !isHiddenOrHasHiddenAncestor else { return }
            let pointer = pointerState(window)
            guard pointer.windowVisible,
                  pointer.frontWindowNumber == window.windowNumber else { return }
            let point = convert(window.convertPoint(fromScreen: pointer.location), from: nil)
            guard visibleRect.contains(point) else { return }
            setCursor(isEnabled ? NSCursor.pointingHand : NSCursor.arrow)
        }

        func refreshCursor() {
            recheck()
            guard !refreshPending else { return }
            refreshPending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.refreshPending = false
                self.recheck()
            }
        }

        override func mouseEntered(with event: NSEvent) { refreshCursor() }
        override func mouseMoved(with event: NSEvent) { recheck() }
        override func cursorUpdate(with event: NSEvent) { recheck() }

        override func mouseExited(with event: NSEvent) {
            if let contentView = window?.contentView {
                window?.invalidateCursorRects(for: contentView)
            }
        }
    }

    func makeNSView(context: Context) -> Area {
        let view = Area()
        view.isEnabled = isEnabled
        return view
    }

    func updateNSView(_ nsView: Area, context: Context) {
        nsView.isEnabled = isEnabled
        nsView.refreshCursor()
    }
}

extension View {
    @ViewBuilder func handCursor() -> some View {
        if Snapshot.active { self } else { background(HandCursorArea()) }
    }
}

private struct ThemeDarkKey: EnvironmentKey { static let defaultValue: Bool? = nil }

extension EnvironmentValues {
    var themeDark: Bool? {
        get { self[ThemeDarkKey.self] }
        set { self[ThemeDarkKey.self] = newValue }
    }
}

struct ThemeScope<Content: View>: View {
    @Environment(\.themeDark) private var dark
    let build: () -> Content

    var body: some View { Theme.scoped(dark, build) }
}

protocol ThemeScoped: View {
    associatedtype Scoped: View
    @ViewBuilder var scopedBody: Scoped { get }
}

extension ThemeScoped {
    var body: some View { ThemeScope { scopedBody } }
}
