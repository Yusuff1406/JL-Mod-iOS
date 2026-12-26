import UIKit

/// On-screen phone keys and touches of the game's own screen.
final class KeyboardView: UIView {
    var profile = Profile() { didSet { setNeedsDisplay() } }
    var layout = KeyLayout()
    private(set) var rects: [String: CGRect] = [:]
    private var visible: Set<String> = []
    private var area = CGRect.zero
    /// Where the game's picture is, and its size in game pixels
    var screen = CGRect.zero
    var screenSize = CGSize(width: 240, height: 320)
    /// While a form of the game is on the screen the keys stay out of its way
    var enabled = true { didSet { if !enabled { releaseAll() }; setNeedsDisplay() } }
    var editing = false { didSet { pinch.isEnabled = editing; releaseAll(); selected = nil; setNeedsDisplay() } }
    private(set) var selected: String? { didSet { onSelect?(selected) } }

    var onKey: ((Int, Int) -> Void)?                 // event type, key code
    var onPointer: ((Int, Int, Int, Int) -> Void)?   // event type, finger, x, y
    var onMenu: (() -> Void)?
    var onSelect: ((String?) -> Void)?
    var onLayout: ((KeyLayout) -> Void)?

    private var held: [UITouch: String] = [:]
    private var fingers: [UITouch: Int] = [:]
    private var repeats: [String: Timer] = [:]
    private var dragStart = CGPoint.zero, dragCentre = CGPoint.zero
    private var hideTimer: Timer?
    private var faded = false
    private lazy var pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched))
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        contentMode = .redraw
        pinch.isEnabled = false
        addGestureRecognizer(pinch)
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(in area: CGRect, unit: CGSize) {
        self.area = area
        (rects, visible) = layout.place(type: profile.keyboardType, in: area, unit: unit)
        releaseAll()
        wake()
        setNeedsDisplay()
    }
    /// The menu key is on the screen, no separate button is needed
    var hasMenuKey: Bool { profile.showKeyboard && enabled && visible.contains("MENU") }
    private var active: [String] { profile.showKeyboard && enabled ? VirtualKey.order.filter { visible.contains($0) } : [] }
    private var covers: Bool { active.contains { rects[$0]?.insetBy(dx: 2, dy: 2).intersects(screen) ?? false } }

    // MARK: drawing

    override func draw(_ dirty: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        if editing {
            for name in VirtualKey.order where !visible.contains(name) { drawKey(c, name, alpha: 0.18) }
        }
        if faded && !editing { return }
        for name in active {
            let r = rects[name] ?? .zero
            let over = r.insetBy(dx: 2, dy: 2).intersects(screen)
            drawKey(c, name, alpha: editing ? 0.9 : profile.keyOpaque && !over ? 1 : CGFloat(profile.keyAlpha) / 255)
        }
    }

    private func drawKey(_ c: CGContext, _ name: String, alpha: CGFloat) {
        guard let key = VirtualKey.all[name], let full = rects[name] else { return }
        let r = full.insetBy(dx: 2, dy: 2)
        let down = held.values.contains(name) || (editing && targets.contains(name))
        let path: UIBezierPath
        switch profile.keyShape {
        case 0: path = UIBezierPath(ovalIn: r)
        case 1: path = UIBezierPath(rect: r)
        default: path = UIBezierPath(roundedRect: r, cornerRadius: min(r.width, r.height) * 0.24)
        }
        UIColor(rgb: down ? profile.keyBackPressed : profile.keyBack, alpha: alpha).setFill()
        path.fill()
        UIColor(rgb: profile.keyOutline, alpha: alpha).setStroke()
        path.lineWidth = 1
        path.stroke()
        let font = UIFont.systemFont(ofSize: min(r.height * 0.46, r.width * 0.5), weight: .medium)
        let text = NSAttributedString(string: key.label, attributes: [.font: font, .foregroundColor: UIColor(rgb: down ? profile.keyTextPressed : profile.keyText, alpha: min(1, alpha + 0.2))])
        let s = text.size()
        text.draw(at: CGPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2))
    }

    // MARK: touches

    private func key(at p: CGPoint, all: Bool = false) -> String? {
        let names = all ? VirtualKey.order : active
        return names.last { visible.contains($0) && rects[$0]!.contains(p) } ?? names.last { rects[$0]!.contains(p) }
    }
    private func gamePoint(_ t: UITouch) -> (Int, Int) {
        let p = t.location(in: self)
        return (Int(((p.x - screen.minX) / max(1, screen.width) * screenSize.width).rounded(.down)), Int(((p.y - screen.minY) / max(1, screen.height) * screenSize.height).rounded(.down)))
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        wake()
        for t in touches {
            let p = t.location(in: self)
            if editing {
                guard held.isEmpty else { continue }
                selected = key(at: p, all: true)
                if let k = selected { held[t] = k; dragStart = p; dragCentre = CGPoint(x: rects[k]!.midX, y: rects[k]!.midY) }
            } else if let k = key(at: p) {
                press(k, t)
            } else if enabled, profile.touch, screen.contains(p) {
                let id = (0..<10).first { i in !fingers.values.contains(i) } ?? 0
                fingers[t] = id
                let g = gamePoint(t)
                onPointer?(3, id, g.0, g.1)
            }
        }
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            if let id = fingers[t] {
                let g = gamePoint(t)
                onPointer?(4, id, g.0, g.1)
            } else if editing, let k = held[t] {
                let p = t.location(in: self)
                move(k, to: CGPoint(x: dragCentre.x + p.x - dragStart.x, y: dragCentre.y + p.y - dragStart.y))
            } else if let old = held[t] {
                // The finger slides from key to key, like on the arrows of a joystick
                let k = key(at: t.location(in: self))
                if k != old {
                    release(old, t)
                    if let k = k, k != "MENU" { press(k, t) } else { held[t] = "" }
                    setNeedsDisplay()
                }
            }
        }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches) }

    private func finish(_ touches: Set<UITouch>) {
        for t in touches {
            if let id = fingers.removeValue(forKey: t) {
                let g = gamePoint(t)
                onPointer?(5, id, g.0, g.1)
            } else if let k = held[t] {
                if editing { held[t] = nil; onLayout?(layout) } else { release(k, t) }
            }
        }
        setNeedsDisplay()
        scheduleFade()
    }

    private func press(_ name: String, _ t: UITouch) {
        let already = held.values.contains(name)
        held[t] = name
        if profile.keyFeedback { haptic.impactOccurred() }
        guard !already, let k = VirtualKey.all[name] else { return }
        if name == "MENU" { return }
        for c in k.codes where !isDown(c, except: name) { onKey?(0, c) }
        startRepeat(name, k.codes)
    }
    private func release(_ name: String, _ t: UITouch) {
        held[t] = nil
        if held.values.contains(name) { return }
        repeats.removeValue(forKey: name)?.invalidate()
        guard let k = VirtualKey.all[name] else { return }
        if name == "MENU" { if t.phase == .ended { onMenu?() }; return }
        for c in k.codes where !isDown(c, except: name) { onKey?(2, c) }
    }
    /// ↖ and ← share a code: it must stay pressed while either of them is held
    private func isDown(_ code: Int, except name: String) -> Bool {
        held.values.contains { $0 != name && VirtualKey.all[$0]?.codes.contains(code) == true }
    }
    private func startRepeat(_ name: String, _ codes: [Int]) {
        repeats[name]?.invalidate()
        repeats[name] = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: false) { [weak self] _ in
            self?.repeats[name] = Timer.scheduledTimer(withTimeInterval: 0.128, repeats: true) { _ in codes.forEach { self?.onKey?(1, $0) } }
        }
    }
    func releaseAll() {
        repeats.values.forEach { $0.invalidate() }
        repeats = [:]
        let names = Set(held.values), old = fingers
        held = [:]
        fingers = [:]
        if editing { return }
        for c in Set(names.flatMap { VirtualKey.all[$0]?.codes ?? [] }) where c != PhoneKey.menu { onKey?(2, c) }
        for (t, id) in old { let g = gamePoint(t); onPointer?(5, id, g.0, g.1) }
    }

    // MARK: hiding

    private func wake() {
        hideTimer?.invalidate()
        if faded { faded = false; setNeedsDisplay() }
        scheduleFade()
    }
    private func scheduleFade() {
        hideTimer?.invalidate()
        guard profile.keyHideDelay > 0, held.isEmpty, !editing, covers else { return }
        hideTimer = Timer.scheduledTimer(withTimeInterval: Double(profile.keyHideDelay) / 1000, repeats: false) { [weak self] _ in
            guard let self = self, self.held.isEmpty, !self.editing else { return }
            self.faded = true
            self.setNeedsDisplay()
        }
    }

    // MARK: editing

    private func move(_ name: String, to centre: CGPoint) {
        var r = rects[name]!
        r.origin = CGPoint(x: centre.x - r.width / 2, y: centre.y - r.height / 2)
        // Sticks to the edges of the keys nearby
        let snap: CGFloat = 7
        for (other, o) in rects where other != name && visible.contains(other) && o.insetBy(dx: -r.width, dy: -r.height).intersects(r) {
            for x in [o.minX, o.maxX, o.minX - r.width, o.maxX - r.width] where abs(x - r.minX) < snap { r.origin.x = x }
            for y in [o.minY, o.maxY, o.minY - r.height, o.maxY - r.height] where abs(y - r.minY) < snap { r.origin.y = y }
        }
        rects[name] = r.moved(into: area)
        remember(name)
        setNeedsDisplay()
    }
    /// Share of the height the picture has, to be kept with an own layout
    var room: Double?

    private func placed(_ name: String) -> KeyLayout.Placed {
        let r = rects[name]!
        return KeyLayout.Placed(x: Double((r.midX - area.minX) / area.width), y: Double((r.midY - area.minY) / area.height), w: Double(r.width / area.width), h: Double(r.height / area.height))
    }
    private func remember(_ name: String) {
        // The first change in this orientation keeps the places of all the other keys too
        if (area.width > area.height ? layout.landscapeKeys : layout.portraitKeys) == nil { snapshot(type: 0) }
        if area.width > area.height { layout.landscapeKeys?[name] = placed(name) } else { layout.portraitKeys?[name] = placed(name) }
    }
    /// An own layout with exactly what is on the screen now
    func snapshot(type: Int) {
        if type != 0 { layout = KeyLayout(); layout.base = type }
        let all = Dictionary(uniqueKeysWithValues: rects.keys.map { ($0, placed($0)) })
        if area.width > area.height { layout.landscapeKeys = all } else { layout.portraitKeys = all; layout.portraitRoom = room }
    }

    enum Scope: Int { case key, group, all }
    var scope = Scope.key { didSet { setNeedsDisplay() } }
    private static let clusters: [Set<String>] = [
        Set((0...9).map { "\($0)" } + ["*", "#"]), ["UP", "DOWN", "LEFT", "RIGHT", "UP_LEFT", "UP_RIGHT", "DOWN_LEFT", "DOWN_RIGHT", "FIRE"], ["L", "R"], ["A", "B", "C", "D"], ["MENU"],
    ]
    /// Keys the resize buttons act on
    var targets: Set<String> {
        if scope == .all { return visible }
        guard let s = selected else { return [] }
        if scope == .key { return [s] }
        return (Self.clusters.first { $0.contains(s) } ?? [s]).intersection(visible.union([s]))
    }
    /// Keys grow from their common centre together with the distances between them, so they never climb onto each other.
    func resize(_ kx: CGFloat, _ ky: CGFloat) {
        let names = targets
        guard let one = names.first else { return }
        let box = names.reduce(rects[one]!) { $0.union(rects[$1]!) }
        let small = names.map { min(rects[$0]!.width, 1000) }.min()!, low = names.map { rects[$0]!.height }.min()!
        let x = min(max(kx, 22 / small), max(1, area.width / box.width)), y = min(max(ky, 22 / low), max(1, area.height / box.height))
        let to = CGRect(x: box.midX - box.width * x / 2, y: box.midY - box.height * y / 2, width: box.width * x, height: box.height * y).moved(into: area)
        for n in names {
            let r = rects[n]!
            rects[n] = CGRect(x: to.minX + (r.minX - box.minX) * x, y: to.minY + (r.minY - box.minY) * y, width: r.width * x, height: r.height * y)
            remember(n)
        }
        setNeedsDisplay()
    }
    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        guard editing else { return }
        if g.state == .began { held = [:] }
        resize(g.scale, g.scale)
        g.scale = 1
        if g.state == .ended { onLayout?(layout) }
    }

    var selectedVisible: Bool { selected.map { visible.contains($0) } ?? false }
    func toggleSelected() {
        guard let s = selected else { return }
        if visible.contains(s) { layout.hidden.insert(s); layout.shown.remove(s) } else { layout.shown.insert(s); layout.hidden.remove(s) }
    }
}
