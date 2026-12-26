import GameController
import UIKit

enum PadButton: String, CaseIterable, Identifiable {
    case up, down, left, right, a, b, x, y, l1, r1, l2, r2, l3, r3, menu, options
    var id: String { rawValue }
    var title: String {
        switch self {
        case .up: return T("Вверх", "Up")
        case .down: return T("Вниз", "Down")
        case .left: return T("Влево", "Left")
        case .right: return T("Вправо", "Right")
        case .a: return "A / ✕"
        case .b: return "B / ○"
        case .x: return "X / □"
        case .y: return "Y / △"
        case .l1: return "L1"
        case .r1: return "R1"
        case .l2: return "L2"
        case .r2: return "R2"
        case .l3: return "L3"
        case .r3: return "R3"
        case .menu: return "Menu"
        case .options: return "Options"
        }
    }
    /// Phone key when the user has not chosen another one
    var standard: Int {
        switch self {
        case .up: return PhoneKey.up
        case .down: return PhoneKey.down
        case .left: return PhoneKey.left
        case .right: return PhoneKey.right
        case .a: return PhoneKey.fire
        case .b: return 48
        case .x: return PhoneKey.softLeft
        case .y: return PhoneKey.softRight
        case .l1: return 49
        case .r1: return 51
        case .l2: return 55
        case .r2: return 57
        case .l3: return 42
        case .r3: return 35
        case .menu: return PhoneKey.menu
        case .options: return 42
        }
    }
}

/// Turns game controllers into phone keys.
final class GamePad {
    var onKey: ((Int, Int) -> Void)?
    var onMenu: (() -> Void)?
    var onConnect: (() -> Void)?
    private var down: Set<PadButton> = []
    private var stick: Set<PadButton> = []
    private var observers: [NSObjectProtocol] = []

    init() {
        observers.append(NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in self?.attach(); self?.onConnect?() })
        attach()
    }
    deinit { stop() }

    func stop() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        for c in GCController.controllers() { c.extendedGamepad?.valueChangedHandler = nil }
    }

    private func attach() {
        for c in GCController.controllers() {
            c.handlerQueue = .main
            c.extendedGamepad?.valueChangedHandler = { [weak self] pad, _ in self?.read(pad) }
        }
    }

    private func read(_ p: GCExtendedGamepad) {
        var now: Set<PadButton> = []
        let pairs: [(GCControllerButtonInput?, PadButton)] = [
            (p.dpad.up, .up), (p.dpad.down, .down), (p.dpad.left, .left), (p.dpad.right, .right),
            (p.buttonA, .a), (p.buttonB, .b), (p.buttonX, .x), (p.buttonY, .y), (p.leftShoulder, .l1), (p.rightShoulder, .r1),
            (p.leftTrigger, .l2), (p.rightTrigger, .r2), (p.leftThumbstickButton, .l3), (p.rightThumbstickButton, .r3), (p.buttonMenu, .menu), (p.buttonOptions, .options),
        ]
        for (b, k) in pairs where b?.isPressed == true { now.insert(k) }
        // The stick lets go a little later than it presses, so the direction does not flicker
        let x = p.leftThumbstick.xAxis.value, y = p.leftThumbstick.yAxis.value
        var s: Set<PadButton> = []
        func limit(_ b: PadButton) -> Float { stick.contains(b) ? 0.35 : 0.5 }
        if x < -limit(.left) { s.insert(.left) }
        if x > limit(.right) { s.insert(.right) }
        if y > limit(.up) { s.insert(.up) }
        if y < -limit(.down) { s.insert(.down) }
        stick = s
        now.formUnion(s)
        for b in down.subtracting(now) { send(b, 2) }
        for b in now.subtracting(down) { send(b, 0) }
        down = now
    }
    private func send(_ b: PadButton, _ type: Int) {
        let code = AppSettings.shared.pad[b.rawValue] ?? b.standard
        if code == PhoneKey.menu { if type == 0 { onMenu?() } } else if code != 0 { onKey?(type, code) }
    }

    /// Keys of a hardware keyboard
    static func code(for key: UIKey) -> Int? {
        switch key.keyCode {
        case .keyboardUpArrow: return PhoneKey.up
        case .keyboardDownArrow: return PhoneKey.down
        case .keyboardLeftArrow: return PhoneKey.left
        case .keyboardRightArrow: return PhoneKey.right
        case .keyboardReturnOrEnter, .keypadEnter, .keyboardSpacebar: return PhoneKey.fire
        case .keyboardF1, .keyboardQ: return PhoneKey.softLeft
        case .keyboardF2, .keyboardE: return PhoneKey.softRight
        case .keyboardDeleteOrBackspace: return PhoneKey.clear
        case .keyboardEscape: return PhoneKey.menu
        case .keypadAsterisk, .keyboardHyphen: return 42
        case .keypadNumLock, .keyboardEqualSign: return 35
        case .keyboard0, .keypad0: return 48
        // Digits of a computer's keypad go from the bottom up, those of a phone from the top down
        case .keyboard1, .keypad7: return 49
        case .keyboard2, .keypad8: return 50
        case .keyboard3, .keypad9: return 51
        case .keyboard4, .keypad4: return 52
        case .keyboard5, .keypad5: return 53
        case .keyboard6, .keypad6: return 54
        case .keyboard7, .keypad1: return 55
        case .keyboard8, .keypad2: return 56
        case .keyboard9, .keypad3: return 57
        default: return nil
        }
    }
}
