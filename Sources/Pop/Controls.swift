import PopCore
import SwiftUI

/// Numeric field with free-form input: lets only digits through,
/// clamps to the range on submit/blur.
struct NumericField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var color: Color = Theme.textPrimary
    var help: String?
    var padTo: Int = 0

    private var digitCap: Int { max(String(range.upperBound).count, padTo) }

    private func commit() {
        if edited, let v = Int(text) { value = NumericInput.clamp(v, into: range) }
        text = display(value)
        edited = false
    }

    private func display(_ value: Int) -> String {
        let digits = "\(value)"
        guard digits.count < padTo else { return digits }
        return String(repeating: "0", count: padTo - digits.count) + digits
    }

    @State private var text = ""
    @State private var edited = false
    @State private var focused = false

    var body: some View {
        field.helpIfAny(help)
    }

    private var field: some View {
        SteadyField(text: Binding(get: { text }, set: { draft in
            text = draft
            edited = true
            if let number = Int(draft), range.contains(number) { value = number }
        }), weight: .semibold, alignment: .center,
                    colour: color, focus: $focused,
                    filter: { NumericInput.filterDigits($0, maxDigits: digitCap) },
                    onSubmit: commit, onEndEditing: commit)
            .frame(width: 44, height: 24)
            .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
            .onAppear { text = display(value) }
            .onChange(of: value) { _, v in
                if !focused { text = display(v) }
            }
    }
}

/// Torrent speed-limit entry bound to a canonical KB/s value.
struct RateLimitField: View {
    @Binding var kb: Int
    let unit: RateUnit
    var color: Color = Theme.textPrimary

    @State private var text = ""
    @State private var focused = false

    var body: some View {
        SteadyField(text: Binding(get: { text }, set: { draft in
            text = draft
            if let rate = RateLimit.parse(draft, unit: unit) { kb = rate }
        }), weight: .semibold, alignment: .center,
                    colour: kb == 0 ? Theme.textTertiary : color, focus: $focused,
                    filter: { Self.filter($0, unit: unit) },
                    onEndEditing: {
                        text = RateLimit.display(kb: kb, unit: unit)
                    })
            .frame(width: 56, height: 24)
            .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
            .onAppear { text = RateLimit.display(kb: kb, unit: unit) }
            .onChange(of: unit) { _, u in text = RateLimit.display(kb: kb, unit: u) }
            .onChange(of: kb) { _, v in
                if !focused { text = RateLimit.display(kb: v, unit: unit) }
            }
    }

    private static func filter(_ raw: String, unit: RateUnit) -> String {
        switch unit {
        case .kb:
            return String(raw.filter(\.isNumber).prefix(6))
        case .mb:
            var seenDot = false, intDigits = 0, fracDigits = 0
            var out = ""
            for ch in raw {
                if ch.isNumber {
                    if seenDot {
                        guard fracDigits < 1 else { continue }
                        fracDigits += 1
                    } else {
                        guard intDigits < 4 else { continue }
                        intDigits += 1
                    }
                    out.append(ch)
                } else if ch == ".", !seenDot {
                    seenDot = true
                    out.append(ch)
                }
            }
            return out
        }
    }
}

/// Compact custom slider (snapshot-safe).
struct MiniSlider: ThemeScoped {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var width: CGFloat? = 110
    var showsNumber = true
    var accessibilityName: String? = nil
    var subdued = false
    var onEditingChanged: (Bool) -> Void = { _ in }
    @Environment(\.isEnabled) private var controlsEnabled

    @State private var text = ""
    @State private var edited = false
    @State private var focused = false

    var scopedBody: some View {
        HStack(spacing: 8) {
            GeometryReader { geo in
                ThemeScope { track(geo) }
            }
            .frame(width: width, height: 14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityName ?? "")
            .accessibilityValue("\(value)")
            .accessibilityHidden(accessibilityName == nil)
            .accessibilityAdjustableAction { direction in
                guard controlsEnabled else { return }
                switch direction {
                case .increment: value = min(range.upperBound, value + 1)
                case .decrement: value = max(range.lowerBound, value - 1)
                @unknown default: break
                }
            }
            if showsNumber { number }
        }
    }

    @ViewBuilder private func track(_ geo: GeometryProxy) -> some View {
        let span = CGFloat(range.upperBound - range.lowerBound)
        let fraction = CGFloat(value - range.lowerBound) / span
        ZStack(alignment: .leading) {
            Capsule()
                .fill(controlsEnabled ? Theme.switchOffBg : Theme.disabledTrack)
                .frame(height: 3)
            Capsule()
                .fill(controlsEnabled ? Theme.accent : Theme.disabledFill)
                .frame(width: max(0, fraction * geo.size.width), height: 3)
            Circle()
                .fill(controlsEnabled ? Theme.sliderThumb(dimmed: subdued) : Theme.disabledForeground)
                .frame(width: 11, height: 11)
                .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                .offset(x: fraction * (geo.size.width - 11))
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { gesture in
                    guard controlsEnabled else { return }
                    onEditingChanged(true)
                    if focused { edited = false; focused = false }
                    let f = min(1, max(0, gesture.location.x / geo.size.width))
                    value = range.lowerBound + Int((f * span).rounded())
                }
                .onEnded { _ in onEditingChanged(false) }
        )
    }

    @ViewBuilder private var number: some View {
        if Snapshot.active {
            Text("\(value)")
                .font(Theme.digits(.caption, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 26, alignment: .trailing)
        } else {
            SteadyField(text: Binding(get: { text }, set: { draft in
                text = draft
                edited = true
                if let typed = Int(draft), range.contains(typed) { value = typed }
            }), size: 11, weight: .semibold, alignment: .right,
                        colour: Theme.textPrimary, focus: $focused,
                        filter: { NumericInput.filterDigits($0, range: range) },
                        onSubmit: commit, onEndEditing: commit, onCancel: cancel)
                .frame(width: 26, height: 14)
                .onAppear { text = "\(value)" }
                .onChange(of: value) { _, v in if !focused { text = "\(v)" } }
        }
    }

    private func commit() {
        if edited { value = NumericInput.commit(text, range: range, fallback: value) }
        text = "\(value)"
        edited = false
    }

    private func cancel() {
        edited = false
        text = "\(value)"
        focused = false
    }
}

/// Shared native pill chip (used in TorrentAddSheet & secondary selectors).
struct SettingChip<Content: View>: ThemeScoped {
    let active: Bool
    var enabled = true
    let action: () -> Void
    private let content: Content
    @Environment(\.isEnabled) private var controlsEnabled
    private var available: Bool { enabled && controlsEnabled }

    init(active: Bool, enabled: Bool = true, action: @escaping () -> Void,
         @ViewBuilder content: () -> Content) {
        self.active = active
        self.enabled = enabled
        self.action = action
        self.content = content()
    }

    var scopedBody: some View {
        Button(action: action) {
            content
                .textSelection(.disabled)
                .foregroundStyle(
                    available
                        ? (active ? Theme.accent : Theme.textSecondary)
                        : Theme.disabledForeground
                )
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(
                    available
                        ? (active ? Theme.accentSoft : Theme.fieldBg)
                        : Theme.disabledSurface,
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(
                            available
                                ? (active ? Theme.accentBorder : Theme.divider)
                                : Theme.disabledStroke,
                            lineWidth: 1
                        )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverDim()
        .disabled(!enabled)
    }
}

extension SettingChip where Content == Text {
    init(_ label: String, active: Bool, enabled: Bool = true, action: @escaping () -> Void) {
        self.init(active: active, enabled: enabled, action: action) {
            Text(label).font(Theme.font(.callout, weight: active ? .semibold : .medium))
        }
    }
}

/// Shared equal-width preset pill used by Awake (`15m`..`∞`) and Keyboard Lock (`1m`..`∞`).
struct PopPresetPill: ThemeScoped {
    let label: String
    let active: Bool
    var loading: Bool = false
    var isInfinity: Bool = false
    var helpText: String = ""
    let action: () -> Void
    @State private var hovering = false

    var scopedBody: some View {
        Button(action: action) {
            ZStack {
                if loading {
                    PopSpinner(size: 10, color: Theme.accent)
                } else {
                    Text(label)
                        .font(Theme.digits(isInfinity ? 15 : 12, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Theme.onAccent : (hovering ? Theme.textPrimary : Theme.textSecondary))
                        .lineLimit(1)
                        .offset(y: isInfinity ? -0.5 : 0)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .background(
                active
                    ? Theme.accent
                    : (loading
                       ? Theme.accentSoft
                       : (hovering ? Theme.hoverBg : Theme.fieldBg)),
                in: RoundedRectangle(cornerRadius: 6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(loading ? Theme.accentBorder : .clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .handCursor()
        .helpIfAny(helpText.isEmpty ? nil : helpText)
    }
}

/// Snapshot-safe compact activity indicator.
struct PopSpinner: View {
    var size: CGFloat = 11
    var color: Color = Theme.accent

    var body: some View {
        if Snapshot.active {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.25), lineWidth: 1.5)
                Circle()
                    .trim(from: 0, to: 0.65)
                    .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .rotationEffect(.degrees(-45))
            }
            .frame(width: size, height: size)
        } else {
            ProgressView()
                .controlSize(.mini)
                .scaleEffect(size / 12.0)
                .frame(width: size, height: size)
        }
    }
}

/// Compact inline notice banner for error or warning states inside any panel section.
struct PopInlineBanner: ThemeScoped {
    enum Tone {
        case error
        case warning
    }

    let tone: Tone
    let message: String
    var actionTitle: String? = nil
    var onAction: (() -> Void)? = nil
    var onDismiss: (() -> Void)? = nil

    private var foreground: Color { tone == .error ? Theme.error : Theme.warning }
    private var background: Color { tone == .error ? Theme.errorBg : Theme.warningBg }

    var scopedBody: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(foreground)
            Text(message)
                .font(Theme.font(.caption, weight: .medium))
                .foregroundStyle(foreground)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let actionTitle, let onAction {
                Button(action: onAction) {
                    Text(actionTitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hoverDim()
            }
            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(foreground.opacity(0.75))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hoverDim()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: 7))
    }
}

/// Section header row shared across all 5 Pop panel sections.
struct PopSectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    init(_ title: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Theme.font(.caption, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 18)
    }
}

extension PopSectionHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

struct ModuleMarkIcon: View {
    let symbol: String
    var color: Color = Theme.textSecondary

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 12))
            .foregroundStyle(color)
            .frame(width: 16, height: 14)
    }
}

/// Text label button: color becomes primary on hover, no background fill.
struct HoverLabel: View {
    let text: String
    var glyph: String? = nil
    var size: CGFloat = 12
    var weight: Font.Weight = .medium
    var color: Color = Theme.textTertiary
    var minWidth: CGFloat? = nil
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 5) {
            if let glyph {
                Image(systemName: glyph)
                    .font(.system(size: size + 1, weight: .regular))
            }
            Text(text)
                .font(Theme.system(size, weight: weight))
        }
        .foregroundStyle(hovering ? Theme.textPrimary : color)
        .frame(minWidth: minWidth)
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onHover { hovering = $0 }
        .handCursor()
    }
}

/// A glyph-only button that brightens tertiary -> primary on hover.
struct HoverIconButton: View {
    let symbol: String
    let action: () -> Void
    var size: CGFloat = 11
    var help: String?
    var isOn = false
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(hovering || isOn ? Theme.textPrimary : Theme.textTertiary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onHover { inside in hovering = inside }
        .handCursor()
        .helpIfAny(help)
    }
}

struct FieldCommitButtons: View {
    let onCommit: () -> Void
    let onCancel: () -> Void
    var lang: AppLanguage = L10n.current

    var body: some View {
        HStack(spacing: 4) {
            HoverIconButton(symbol: "xmark", action: onCancel,
                            help: L10n.t(.quitCancel, lang))
            HoverIconButton(symbol: "checkmark", action: onCommit,
                            help: L10n.t(.fieldCommit, lang))
        }
    }
}

struct HoverDeleteX: View {
    let action: () -> Void
    var commandAction: (() -> Void)? = nil
    var help: String?
    var size: CGFloat = 20

    var body: some View {
        Button {
            if let commandAction, NSEvent.modifierFlags.contains(.command) {
                commandAction()
            } else {
                action()
            }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverHighlight(4)
        .helpIfAny(help)
    }
}

struct RowDeleteConfirm: View {
    let lang: AppLanguage
    let onDelete: () -> Void
    let onCancel: () -> Void
    var reserve: CGFloat = 20

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onCancel) {
                HoverLabel(text: L10n.t(.quitCancel, lang), size: 11, color: Theme.textTertiary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help(L10n.t(.quitCancel, lang))
            Button(action: onDelete) {
                HoverLabel(text: L10n.t(.trackerDelete, lang), size: 11, weight: .semibold, color: Theme.error)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L10n.t(.trackerDelete, lang))
            if reserve > 0 {
                Color.clear.frame(width: reserve, height: 1)
            }
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(2)
    }
}

enum RowMark {
    static let box: CGFloat = 15
    static let glyph: CGFloat = 10.5
    static let starDrop: CGFloat = 0.5
}

enum RowCircle {
    static let diameter: CGFloat = 18
    static let checkboxDiameter: CGFloat = 16
    static let gutter: CGFloat = 20
    static let glyphSize: CGFloat = 9
    static let strokeWidth: CGFloat = 1.5
}

private struct PlayTriangleShape: Shape {
    var inset: CGFloat = 0
    var round: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let triangle = corners(in: rect)
        guard round > 0 else { return triangle }
        let width = min(rect.width, rect.height) * round
        return triangle.union(triangle.strokedPath(
            StrokeStyle(lineWidth: width, lineJoin: .round)))
    }

    private func corners(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.minY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        path.closeSubpath()
        return path
    }
}

struct PlayGlyph: View {
    let color: Color
    var box: CGFloat
    var round: CGFloat = 0.46

    var body: some View {
        PlayTriangleShape(inset: box * round / 2, round: round)
            .fill(color)
            .frame(width: box, height: box)
            .offset(x: box * 0.06)
    }
}

private struct StarShape: Shape {
    var inset: CGFloat = 0
    var round: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let star = points(in: rect)
        guard round > 0 else { return star }
        let width = min(rect.width, rect.height) * round
        return star.union(star.strokedPath(
            StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)))
    }

    private func points(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: inset, dy: inset)
        let center = CGPoint(x: box.midX, y: box.midY)
        let outer = min(box.width, box.height) / 2
        let inner = outer * 0.42
        var path = Path()
        for step in 0..<10 {
            let radius = step.isMultiple(of: 2) ? outer : inner
            let angle = -.pi / 2 + CGFloat(step) * .pi / 5
            let point = CGPoint(x: center.x + cos(angle) * radius,
                                y: center.y + sin(angle) * radius)
            step == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

struct StarGlyph: View {
    let color: Color
    var box: CGFloat
    var filled: Bool = true
    var round: CGFloat = 0.16

    var body: some View {
        let shape = StarShape(inset: box * round / 2, round: round)
        Group {
            if filled {
                shape.fill(color)
            } else {
                shape.stroke(color, style: StrokeStyle(lineWidth: max(1.1, box * 0.09),
                                                       lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: box, height: box)
    }
}

struct TransportCircle: View {
    let systemName: String
    let filled: Bool
    var diameter: CGFloat = RowCircle.diameter
    var iconSize: CGFloat = RowCircle.glyphSize
    var fillColor: Color = Theme.accent
    var strokeColor: Color = Theme.controlStroke
    var glyphColor: Color? = nil

    var body: some View {
        let glyph = glyphColor ?? (filled ? Theme.onAccent : Theme.textPrimary)
        Group {
            if systemName == "play.fill" {
                PlayGlyph(color: glyph, box: diameter * 0.38, round: 0.36)
            } else if systemName.isEmpty {
                Color.clear
            } else {
                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: .bold))
                    .foregroundStyle(glyph)
            }
        }
        .frame(width: diameter, height: diameter)
        .background(filled ? fillColor : .clear, in: Circle())
        .overlay {
            if !filled { Circle().strokeBorder(strokeColor, lineWidth: RowCircle.strokeWidth) }
        }
        .contentShape(Circle())
    }
}

private struct MenuTargetOutline: ViewModifier {
    let radius: CGFloat
    let depth: Int
    @State private var hovered = false
    @State private var target = false
    @MainActor private static var deepest = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .stroke(Theme.accent.opacity(0.6), lineWidth: 1)
                    .opacity(target ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .onHover { hovered = $0 }
            .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { _ in
                guard hovered else { return }
                Self.deepest = max(Self.deepest, depth)
                DispatchQueue.main.async { target = hovered && depth == Self.deepest }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)) { _ in
                Self.deepest = -1
                target = false
            }
    }
}

extension View {
    func menuTargetOutline(_ radius: CGFloat, depth: Int = 0) -> some View {
        modifier(MenuTargetOutline(radius: radius, depth: depth))
    }
}
