import CoreGraphics
import Foundation

/// Phone keys by the codes the emulator core understands.
struct PhoneKey {
    let code: Int
    let title: String
    static let menu = 9999
    static let up = -1, down = -2, left = -3, right = -4, fire = -5, softLeft = -6, softRight = -7, clear = -8, send = -10, end = -11
    static let all: [PhoneKey] = [
        PhoneKey(code: up, title: T("Вверх", "Up")), PhoneKey(code: down, title: T("Вниз", "Down")),
        PhoneKey(code: left, title: T("Влево", "Left")), PhoneKey(code: right, title: T("Вправо", "Right")),
        PhoneKey(code: fire, title: T("Огонь (центр)", "Fire (centre)")),
        PhoneKey(code: softLeft, title: T("Левая софт-клавиша", "Left soft key")), PhoneKey(code: softRight, title: T("Правая софт-клавиша", "Right soft key")),
    ] + (0...9).map { PhoneKey(code: 48 + $0, title: "\($0)") } + [
        PhoneKey(code: 42, title: "*"), PhoneKey(code: 35, title: "#"),
        PhoneKey(code: clear, title: "C (Clear)"), PhoneKey(code: send, title: T("Вызов", "Call")), PhoneKey(code: end, title: T("Отбой", "End call")),
    ]
}

/// The same keys and names as in KeyTables.
struct VirtualKey {
    let name: String
    let codes: [Int]             // two for diagonals
    let label: String
    let group: Int               // keys of a group are resized together

    static let all: [String: VirtualKey] = {
        var out: [String: VirtualKey] = [:]
        func add(_ n: String, _ c: [Int], _ l: String, _ g: Int) { out[n] = VirtualKey(name: n, codes: c, label: l, group: g) }
        for i in 0...9 { add("\(i)", [48 + i], "\(i)", 3) }
        add("*", [42], "✱", 3); add("#", [35], "#", 3)
        add("L", [PhoneKey.softLeft], "L", 1); add("R", [PhoneKey.softRight], "R", 1)
        add("A", [-13], "A", 2); add("B", [-14], "B", 2); add("C", [PhoneKey.end], "C", 2); add("D", [PhoneKey.send], "D", 2)
        add("UP", [PhoneKey.up], "↑", 0); add("DOWN", [PhoneKey.down], "↓", 0); add("LEFT", [PhoneKey.left], "←", 0); add("RIGHT", [PhoneKey.right], "→", 0)
        add("UP_LEFT", [PhoneKey.up, PhoneKey.left], "↖", 0); add("UP_RIGHT", [PhoneKey.up, PhoneKey.right], "↗", 0)
        add("DOWN_LEFT", [PhoneKey.down, PhoneKey.left], "↙", 0); add("DOWN_RIGHT", [PhoneKey.down, PhoneKey.right], "↘", 0)
        add("FIRE", [PhoneKey.fire], "F", 4); add("MENU", [PhoneKey.menu], "☰", 5)
        return out
    }()
    static let order = KeyTables.rows[3]!.split(separator: "\n").map { String($0.split(separator: " ")[0]) }
}

/// The user's own arrangement on top of one of the standard layouts.
struct KeyLayout: Codable, Equatable {
    /// Centre and size of a key as shares of the screen
    struct Placed: Codable, Equatable { var x: Double, y: Double, w: Double, h: Double }
    struct Point: Codable, Equatable { var x: Double, y: Double }
    var base = 3
    var portraitKeys: [String: Placed]?
    var landscapeKeys: [String: Placed]?
    var portraitRoom: Double?              // share of the height left to the picture
    // Version 1.0 kept only centres and a scale per group
    var portrait: [String: Point] = [:]
    var landscape: [String: Point] = [:]
    var scale: [Int: Double] = [:]         // by key group
    var hidden: Set<String> = []
    var shown: Set<String> = []

    static let types: [(Int, String)] = [
        (3, T("Цифры и стрелки", "Digits and arrows")), (4, T("Стрелки и цифры", "Arrows and digits")),
        (1, T("Телефонная", "Phone")), (2, T("Телефонная со стрелками", "Phone with arrows")),
        (5, T("Цифры", "Digits")), (6, T("Стрелки", "Arrows")), (0, T("Своя", "Custom")),
    ]

    private struct Rule { let key: String, origin: String, side: String, visible: Bool }
    private static let rules: [Int: [Rule]] = KeyTables.rows.mapValues { text in
        text.split(separator: "\n").map { line in
            let p = line.split(separator: " ").map(String.init)
            return Rule(key: p[0], origin: p[1], side: p[2], visible: p[3] == "1")
        }
    }

    var isEmpty: Bool { portraitKeys == nil && landscapeKeys == nil && portrait.isEmpty && landscape.isEmpty }
    /// Keys that a standard layout shows, counted in key sizes
    static func columns(_ type: Int) -> CGFloat { [1: 6, 2: 6, 5: 5, 6: 5][type] ?? 6.2 }
    static func rows(_ type: Int) -> CGFloat { [1: 3.75, 2: 3.75, 6: 3][type] ?? 4 }

    static func isPhone(_ type: Int) -> Bool { type == 1 || type == 2 }

    /// Rectangles of all keys; `visible` tells which of them are on the screen.
    func place(type: Int, in area: CGRect, unit: CGSize) -> (rects: [String: CGRect], visible: Set<String>) {
        let variant = type == 0 ? base : type
        let rules = KeyLayout.rules[variant] ?? KeyLayout.rules[3]!
        let phone = KeyLayout.isPhone(variant)
        let size = CGSize(width: unit.width * (phone ? 2 : 1), height: unit.height * (phone ? 0.75 : 1))
        var rects: [String: CGRect] = [:], visible: Set<String> = []
        let byKey = Dictionary(uniqueKeysWithValues: rules.map { ($0.key, $0) })
        func rect(_ key: String, _ depth: Int) -> CGRect {
            if let r = rects[key] { return r }
            guard let rule = byKey[key], depth < 30 else { return .zero }
            let o = rule.origin == "SCREEN" ? area : rect(rule.origin, depth + 1)
            var r = CGRect(origin: CGPoint(x: o.midX - size.width / 2, y: o.midY - size.height / 2), size: size)
            let inside = rule.side.hasPrefix("INT"), side = rule.side.dropFirst(4)
            if side.contains("NORTH") { r.origin.y = inside ? o.minY : o.minY - size.height }
            if side.contains("SOUTH") { r.origin.y = inside ? o.maxY - size.height : o.maxY }
            if side.hasSuffix("WEST") { r.origin.x = inside ? o.minX : o.minX - size.width }
            if side.hasSuffix("EAST") { r.origin.x = inside ? o.maxX - size.width : o.maxX }
            rects[key] = r
            return r
        }
        for r in rules {
            _ = rect(r.key, 0)
            if r.visible { visible.insert(r.key) }
        }
        if type == 0 {
            let wide = area.width > area.height
            if let own = wide ? landscapeKeys : portraitKeys {
                for (key, p) in own {
                    let w = min(CGFloat(p.w), 1) * area.width, h = min(CGFloat(p.h), 1) * area.height
                    rects[key] = CGRect(x: area.minX + CGFloat(p.x) * area.width - w / 2, y: area.minY + CGFloat(p.y) * area.height - h / 2, width: w, height: h).moved(into: area)
                }
                return (rects, visible.union(shown).subtracting(hidden))
            }
            let own = wide ? landscape : portrait
            for (key, var r) in rects {
                let s = CGFloat(scale[VirtualKey.all[key]?.group ?? 0] ?? 1)
                var c = CGPoint(x: r.midX, y: r.midY)
                if let p = own[key] { c = CGPoint(x: area.minX + CGFloat(p.x) * area.width, y: area.minY + CGFloat(p.y) * area.height) }
                r.size = CGSize(width: r.width * s, height: r.height * s)
                r.origin = CGPoint(x: min(max(c.x - r.width / 2, area.minX), area.maxX - r.width), y: min(max(c.y - r.height / 2, area.minY), area.maxY - r.height))
                rects[key] = r
            }
            visible = visible.union(shown).subtracting(hidden)
        }
        return (rects, visible)
    }
}

extension CGRect {
    func moved(into area: CGRect) -> CGRect {
        var r = self
        r.origin.x = max(area.minX, min(r.minX, area.maxX - r.width))
        r.origin.y = max(area.minY, min(r.minY, area.maxY - r.height))
        return r
    }
}
