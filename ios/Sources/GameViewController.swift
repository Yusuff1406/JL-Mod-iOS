import Combine
import SwiftUI
import UIKit

final class GameViewController: UIViewController, UIKeyInput {
    private let game: Game, midlet: Midlet
    private(set) var profile: Profile
    private let session = GameSession()
    private let backdrop = UIImageView()
    private let screen = ScreenView(frame: .zero)
    private let keys = KeyboardView(frame: .zero)
    private let forms = FormModel()
    private var formHost: UIHostingController<FormHost>!
    private let menuButton = UIButton(type: .system)
    private let fps = UILabel()
    private let editor = UIStackView()
    private var resizeButtons: [UIButton] = []
    private var hideButton = UIButton(type: .system)
    private let closing = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private var link: CADisplayLink?
    private let pad = GamePad()
    private var watch: AnyCancellable?
    private var fpsStart = CACurrentMediaTime(), fpsFrame: UInt64 = 0
    private var ended = false, paused = false, leaving = false
    private var lockedOrientation: UIInterfaceOrientationMask?
    private var typing = false
    private var roomShare = 1.0
    private let scopes = UISegmentedControl(items: [T("Кнопка", "Key"), T("Группа", "Group"), T("Все", "All")])

    init(game: Game, midlet: Midlet) {
        self.game = game
        self.midlet = midlet
        profile = game.config.load()
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: system

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { false }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if let l = lockedOrientation { return l }
        switch profile.orientation {
        case 2: return .portrait
        case 3: return .landscape
        default: return .all
        }
    }
    override var canBecomeFirstResponder: Bool { true }

    // MARK: life

    override func viewDidLoad() {
        super.viewDidLoad()
        backdrop.contentMode = .scaleAspectFill
        backdrop.clipsToBounds = true
        view.addSubview(backdrop)
        view.addSubview(screen)
        view.addSubview(keys)

        fps.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        fps.textColor = .white
        fps.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        fps.textAlignment = .center
        fps.layer.cornerRadius = 5
        fps.clipsToBounds = true
        view.addSubview(fps)

        menuButton.setImage(UIImage(systemName: "line.3.horizontal", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)), for: .normal)
        menuButton.tintColor = .white
        menuButton.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        menuButton.layer.cornerRadius = 18
        menuButton.accessibilityLabel = T("Меню эмулятора", "Emulator menu")
        menuButton.addAction(UIAction { [weak self] _ in self?.openMenu() }, for: .touchUpInside)
        view.addSubview(menuButton)

        buildEditor()

        formHost = UIHostingController(rootView: FormHost(model: forms))
        formHost.view.backgroundColor = .clear
        addChild(formHost)
        view.addSubview(formHost.view)
        formHost.didMove(toParent: self)
        formHost.view.isHidden = true
        watch = forms.objectWillChange.sink { [weak self] in DispatchQueue.main.async { self?.formsChanged() } }

        closing.isHidden = true
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.color = .white
        spinner.startAnimating()
        closing.contentView.addSubview(spinner)
        view.addSubview(closing)

        keys.onKey = { [weak self] type, code in self?.session.post(type, code) }
        keys.onPointer = { [weak self] type, id, x, y in self?.session.post(type, id, x, y) }
        keys.onMenu = { [weak self] in self?.openMenu() }
        keys.onLayout = { [weak self] l in self?.game.config.save(l) }
        keys.onSelect = { [weak self] _ in self?.updateEditor() }
        pad.onKey = { [weak self] type, code in self?.session.post(type, code) }
        pad.onMenu = { [weak self] in self?.openMenu() }
        forms.post = { [weak self] type, a, b, c, text in self?.session.post(type, a, b, c, text) }
        session.onScreen = { [weak self] s in self?.forms.show(s) }
        session.onEnd = { [weak self] e in self?.finished(e) }

        apply(profile)
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(pause), name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(resume), name: UIApplication.didBecomeActiveNotification, object: nil)
        session.start(game: game, midlet: midlet, profile: profile)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIApplication.shared.isIdleTimerDisabled = AppSettings.shared.keepAwake
        if link == nil {
            link = CADisplayLink(target: self, selector: #selector(tick))
            link?.add(to: .main, forMode: .common)
        }
        becomeFirstResponder()
        #if targetEnvironment(simulator)
        let demo = UserDefaults.standard.string(forKey: "demo")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if demo == "menu", self.presentedViewController == nil { self.openMenu() }
            if demo == "digits" { var p = self.profile; p.keyboardType = 5; p.showFps = true; self.apply(p) }
            if demo == "edit" {
                self.edit(true)
                self.scopes.selectedSegmentIndex = 2
                self.keys.scope = .all
                self.keys.resize(0.8, 0.8)
                self.saveLayout()
            }
            if demo == "exit" { self.leave() }
            if demo == "form" { self.session.post(0, PhoneKey.softLeft); self.session.post(2, PhoneKey.softLeft) }
        }
        #endif
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard ended else { return }
        link?.invalidate()
        link = nil
    }

    @objc private func pause() {
        guard !paused, !ended else { return }
        paused = true
        keys.releaseAll()
        session.post(30)
        jl_audio_set_paused(1)
    }
    @objc private func resume() {
        guard paused, !ended else { return }
        paused = false
        jl_audio_set_paused(0)
        session.post(31)
    }

    func leave() {
        guard !leaving else { return }
        leaving = true
        closing.isHidden = false
        closing.alpha = 0
        UIView.animate(withDuration: 0.2) { self.closing.alpha = 1 }
        jl_request_stop()
    }

    private func finished(_ error: String?) {
        ended = true
        pad.stop()
        UIApplication.shared.isIdleTimerDisabled = false
        NotificationCenter.default.removeObserver(self)
        let close = {
            self.presentingViewController?.dismiss(animated: true)
            Library.shared.reload()
        }
        guard let error = error, !leaving else { close(); return }
        let show = {
            let a = UIAlertController(title: T("Игра остановилась", "The game has stopped"), message: String(error.prefix(600)), preferredStyle: .alert)
            a.addAction(UIAlertAction(title: T("Скопировать", "Copy"), style: .default) { _ in
                UIPasteboard.general.string = (try? String(contentsOf: Folders.log, encoding: .utf8)) ?? error
                close()
            })
            a.addAction(UIAlertAction(title: T("Закрыть", "Close"), style: .cancel) { _ in close() })
            self.present(a, animated: true)
        }
        if presentedViewController != nil { dismiss(animated: false, completion: show) } else { show() }
    }

    // MARK: picture

    @objc private func tick() {
        if screen.update() { view.setNeedsLayout() }
        let now = CACurrentMediaTime()
        if profile.showFps, now - fpsStart >= 1 {
            let n = jl_frame_number()
            fps.text = String(format: "%.0f", Double(n &- fpsFrame) / (now - fpsStart))
            fpsFrame = n
            fpsStart = now
        }
    }

    func apply(_ p: Profile) {
        let old = profile
        profile = p
        if p != old { game.config.save(p) }
        view.backgroundColor = UIColor(rgb: p.background)
        backdrop.image = p.skin.isEmpty ? nil : UIImage(contentsOfFile: Folders.skins.appendingPathComponent(p.skin).path)
        screen.filter = p.filter
        fps.isHidden = !p.showFps
        fps.text = "0"
        keys.profile = p
        keys.layout = game.config.loadLayout()
        if p.fpsLimit != old.fpsLimit { session.post(50, p.fpsLimit) }
        if p.orientation != old.orientation { refreshOrientation() }
        view.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let bounds = view.bounds
        backdrop.frame = bounds
        keys.frame = bounds
        formHost.view.frame = bounds
        closing.frame = bounds
        closing.contentView.subviews.first?.center = CGPoint(x: bounds.midX, y: bounds.midY)

        let inset = view.safeAreaInsets
        var area = bounds.inset(by: inset)
        if bounds.width > bounds.height { // the same margins on both sides keep the picture in the middle
            let side = max(inset.left, inset.right)
            area = CGRect(x: side, y: inset.top, width: bounds.width - 2 * side, height: bounds.height - inset.top - inset.bottom)
        } else if inset.bottom > 20 { area.size.height += inset.bottom - 20 } // up to the home indicator
        let size = screen.frameSize == .zero ? CGSize(width: profile.width, height: profile.height) : screen.frameSize
        let place = arrange(size, area)
        screen.frame = place.screen
        keys.screen = place.screen
        keys.screenSize = size
        keys.arrange(in: area, unit: place.unit)

        let own = keys.hasMenuKey && !keys.editing
        menuButton.isHidden = own || keys.editing || forms.isCovering
        // Beside the camera, where the game has no picture anyway
        let ears = bounds.height > bounds.width && inset.top >= 44
        menuButton.frame = CGRect(x: area.maxX - (ears ? 58 : 42), y: ears ? inset.top - 42 : area.minY + 6, width: 36, height: 36)
        fps.frame = CGRect(x: area.minX + (ears ? 26 : 6), y: ears ? inset.top - 33 : area.minY + 6, width: 34, height: 18)
        editor.frame = CGRect(x: area.midX - min(372, area.width - 8) / 2, y: area.minY + 6, width: min(372, area.width - 8), height: 92)
    }

    /// Finds the size of the keys and of the picture. In portrait they share the height, so the keys do not cover the game,
    /// and the keys take all the room that is left.
    private func arrange(_ size: CGSize, _ area: CGRect) -> (screen: CGRect, unit: CGSize) {
        let short = min(area.width, area.height), tall = area.height > area.width, layout = keys.layout
        let own = profile.keyboardType == 0, type = own ? layout.base : profile.keyboardType
        let rows = KeyLayout.rows(type), columns = KeyLayout.columns(type), scale = own ? 1 : CGFloat(profile.keyScale) / 100
        let normal = min(short / 6, 88)
        var unit = CGSize(width: normal, height: normal)
        var room = area
        func top(_ u: CGSize) -> CGFloat {
            let p = layout.place(type: type, in: area, unit: u)
            return p.visible.compactMap { p.rects[$0]?.minY }.min() ?? area.maxY
        }
        let wanted = min(area.width * size.height / size.width, area.height) * CGFloat(profile.scaleRatio) / 100 + CGFloat(profile.padding)
        if own, tall, layout.portraitKeys != nil {
            if let r = layout.portraitRoom, profile.showKeyboard, profile.scaleType == 1 { room.size.height = area.height * CGFloat(min(1, max(0.2, r))) }
        } else if own, tall, !layout.portrait.isEmpty { // arranged in version 1.0
            while unit.width > normal * 0.72, top(unit) < area.minY + wanted { unit.width -= 1; unit.height -= 1 }
            if profile.showKeyboard, profile.scaleType == 1 { room.size.height = max(area.height * 0.35, top(unit) - area.minY - 4) }
        } else if tall {
            let left = (area.height - wanted - 6) / rows
            var h = profile.scaleType == 1 ? min(max(left, normal * 0.72), min(short * 0.24, 110)) : normal
            h = min(h * scale, area.height * 0.6 / rows)
            unit = CGSize(width: min(area.width / columns, h * 1.5, 130) * min(1, scale), height: h)
            if profile.showKeyboard, profile.scaleType == 1 { room.size.height = min(area.height, max(area.height * 0.35, top(unit) - area.minY - 4)) }
        } else {
            let u = min(normal * scale, area.height / rows, area.width / 2 / 3)
            unit = CGSize(width: u, height: u)
        }
        roomShare = Double(room.height / area.height)
        var w = size.width, h = size.height
        switch profile.scaleType {
        case 0: break
        case 2: w = room.width; h = room.height
        default:
            let k = min(room.width / size.width, room.height / size.height)
            w = size.width * k; h = size.height * k
        }
        w *= CGFloat(profile.scaleRatio) / 100
        h *= CGFloat(profile.scaleRatio) / 100
        let pad = CGFloat(profile.padding)
        var r = CGRect(x: room.midX - w / 2, y: room.midY - h / 2, width: w, height: h)
        switch profile.gravity {
        case 0: r.origin.x = room.minX + pad
        case 1: r.origin.y = room.minY + pad
        case 3: r.origin.x = room.maxX - w - pad
        case 4: r.origin.y = room.maxY - h - pad
        default: break
        }
        let s = view.window?.screen.scale ?? 2
        r = CGRect(x: (r.minX * s).rounded() / s, y: (r.minY * s).rounded() / s, width: (r.width * s).rounded() / s, height: (r.height * s).rounded() / s)
        return (r, unit)
    }

    private func formsChanged() {
        let on = forms.isCovering
        formHost.view.isHidden = !on
        keys.enabled = !on
        view.setNeedsLayout()
        if !on { view.endEditing(true); if !typing { becomeFirstResponder() } }
    }

    // MARK: menu

    func openMenu() {
        guard presentedViewController == nil, !leaving, !ended else { return }
        keys.releaseAll()
        let c = UIHostingController(rootView: GameMenu(title: game.name, profile: profile, orientationLocked: lockedOrientation != nil, action: { [weak self] in self?.menu($0) }).tint(Color("AccentColor")))
        if let s = c.sheetPresentationController {
            s.detents = [.medium(), .large()]
            s.prefersGrabberVisible = true
        }
        present(c, animated: true)
    }

    private func menu(_ a: GameMenu.Action) {
        switch a {
        case .change(let p): apply(p)
        case .screenshot:
            dismiss(animated: true)
            if let i = ScreenView.snapshot() { UIImageWriteToSavedPhotosAlbum(i, nil, nil, nil); toast(T("Скриншот сохранён в «Фото»", "The screenshot is in Photos")) }
        case .edit: dismiss(animated: true) { self.edit(true) }
        case .saveLayout: dismiss(animated: true) { self.nameLayout() }
        case .useLayout(let name): dismiss(animated: true) { self.use(name) }
        case .type:
            dismiss(animated: true) {
                self.typing.toggle()
                self.resignFirstResponder()
                self.becomeFirstResponder()
                self.reloadInputViews()
            }
        case .lock:
            if lockedOrientation == nil {
                switch view.window?.windowScene?.interfaceOrientation {
                case .landscapeLeft: lockedOrientation = .landscapeLeft
                case .landscapeRight: lockedOrientation = .landscapeRight
                case .portraitUpsideDown: lockedOrientation = .portraitUpsideDown
                default: lockedOrientation = .portrait
                }
            } else { lockedOrientation = nil }
            refreshOrientation()
        case .exit: dismiss(animated: true) { self.leave() }
        case .close: dismiss(animated: true)
        }
    }

    private func refreshOrientation() {
        if #available(iOS 16, *) {
            setNeedsUpdateOfSupportedInterfaceOrientations()
            view.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: supportedInterfaceOrientations)) { _ in }
        } else {
            if profile.orientation == 2 { UIDevice.current.setValue(UIInterfaceOrientation.portrait.rawValue, forKey: "orientation") }
            if profile.orientation == 3 { UIDevice.current.setValue(UIInterfaceOrientation.landscapeRight.rawValue, forKey: "orientation") }
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }

    private func toast(_ text: String) {
        let l = UILabel()
        l.text = text
        l.font = .preferredFont(forTextStyle: .subheadline)
        l.textColor = .white
        l.backgroundColor = UIColor.black.withAlphaComponent(0.75)
        l.textAlignment = .center
        l.layer.cornerRadius = 10
        l.clipsToBounds = true
        let s = l.intrinsicContentSize
        l.frame = CGRect(x: view.bounds.midX - s.width / 2 - 14, y: view.safeAreaInsets.top + 60, width: s.width + 28, height: 38)
        view.addSubview(l)
        UIView.animate(withDuration: 0.3, delay: 1.6, options: []) { l.alpha = 0 } completion: { _ in l.removeFromSuperview() }
    }

    // MARK: layout editor

    private func buildEditor() {
        func button(_ icon: String, _ name: String, _ f: @escaping () -> Void) -> UIButton {
            let b = UIButton(type: .system)
            b.setImage(UIImage(systemName: icon), for: .normal)
            b.accessibilityLabel = name
            b.tintColor = .white
            b.addAction(UIAction { _ in f() }, for: .touchUpInside)
            return b
        }
        func size(_ icon: String, _ name: String, _ x: CGFloat, _ y: CGFloat) -> UIButton {
            let b = button(icon, name) { [weak self] in
                self?.keys.resize(x, y)
                self?.saveLayout()
            }
            resizeButtons.append(b)
            return b
        }
        func label(_ icon: String) -> UIView {
            let v = UIImageView(image: UIImage(systemName: icon))
            v.tintColor = UIColor(white: 0.6, alpha: 1)
            v.contentMode = .center
            return v
        }
        editor.axis = .vertical
        editor.distribution = .fillEqually
        editor.backgroundColor = UIColor(white: 0.12, alpha: 0.95)
        editor.layer.cornerRadius = 14
        editor.isLayoutMarginsRelativeArrangement = true
        editor.layoutMargins = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)

        scopes.selectedSegmentIndex = 0
        scopes.overrideUserInterfaceStyle = .dark
        scopes.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            self.keys.scope = KeyboardView.Scope(rawValue: self.scopes.selectedSegmentIndex) ?? .key
            self.updateEditor()
        }, for: .valueChanged)
        let done = UIButton(type: .system)
        done.setTitle(T("Готово", "Done"), for: .normal)
        done.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        done.tintColor = UIColor(rgb: 0x68BED1)
        done.addAction(UIAction { [weak self] _ in self?.edit(false) }, for: .touchUpInside)
        done.setContentHuggingPriority(.required, for: .horizontal)
        done.setContentCompressionResistancePriority(.required, for: .horizontal)
        let first = UIStackView(arrangedSubviews: [scopes, done])
        first.spacing = 14
        first.alignment = .center

        hideButton = button("eye.slash", T("Скрыть или показать", "Hide or show")) { [weak self] in
            self?.keys.toggleSelected()
            self?.saveLayout()
        }
        let second = UIStackView(arrangedSubviews: [
            label("arrow.left.and.right"), size("minus", T("Уже", "Narrower"), 1 / 1.08, 1), size("plus", T("Шире", "Wider"), 1.08, 1),
            label("arrow.up.and.down"), size("minus", T("Ниже", "Lower"), 1, 1 / 1.08), size("plus", T("Выше", "Taller"), 1, 1.08),
            hideButton,
            button("arrow.counterclockwise", T("Вернуть стандартную", "Back to standard")) { [weak self] in
                guard let self = self else { return }
                let base = self.keys.layout.base
                self.keys.layout = KeyLayout()
                self.keys.layout.base = base
                self.saveLayout()
            },
            button("square.and.arrow.down", T("Сохранить под именем", "Save with a name")) { [weak self] in self?.nameLayout() },
        ])
        second.distribution = .fillEqually
        editor.addArrangedSubview(first)
        editor.addArrangedSubview(second)
        editor.isHidden = true
        view.addSubview(editor)
        updateEditor()
    }

    private func edit(_ on: Bool) {
        if on {
            adopt()
            var p = profile
            p.showKeyboard = true
            apply(p)
        } else { game.config.save(keys.layout) }
        keys.editing = on
        editor.isHidden = !on
        updateEditor()
        view.setNeedsLayout()
    }
    /// Turns what is on the screen into the user's own layout
    private func adopt() {
        guard profile.keyboardType != 0 || keys.layout.isEmpty else { return }
        view.layoutIfNeeded()
        let old = keys.layout
        if profile.keyboardType != 0, !old.isEmpty, !LayoutLibrary.contains(old) {
            LayoutLibrary.save(old, as: game.name + T(" (прежняя)", " (previous)"))
        }
        keys.snapshot(type: profile.keyboardType, room: roomShare)
        game.config.save(keys.layout)
        var p = profile
        p.keyboardType = 0
        apply(p)
    }
    private func saveLayout() {
        game.config.save(keys.layout)
        view.setNeedsLayout()
        updateEditor()
    }
    private func updateEditor() {
        resizeButtons.forEach { $0.isEnabled = !keys.targets.isEmpty }
        hideButton.isEnabled = keys.selected != nil
        hideButton.setImage(UIImage(systemName: keys.selected == nil || keys.selectedVisible ? "eye.slash" : "eye"), for: .normal)
    }

    private func nameLayout() {
        let a = UIAlertController(title: T("Сохранить раскладку", "Save the layout"), message: T("Её можно будет выбрать в любой игре.", "Any game will be able to use it."), preferredStyle: .alert)
        a.addTextField { f in
            f.text = LayoutLibrary.freeName
            f.clearButtonMode = .whileEditing
        }
        a.addAction(UIAlertAction(title: T("Отмена", "Cancel"), style: .cancel))
        a.addAction(UIAlertAction(title: T("Сохранить", "Save"), style: .default) { [weak self, weak a] _ in
            let name = (a?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let self = self, !name.isEmpty else { return }
            guard LayoutLibrary.exists(name) else { self.store(name); return }
            let q = UIAlertController(title: T("Заменить «\(name)»?", "Replace “\(name)”?"), message: nil, preferredStyle: .alert)
            q.addAction(UIAlertAction(title: T("Отмена", "Cancel"), style: .cancel))
            q.addAction(UIAlertAction(title: T("Заменить", "Replace"), style: .destructive) { _ in self.store(name) })
            self.present(q, animated: true)
        })
        present(a, animated: true)
    }
    private func store(_ name: String) {
        adopt()
        LayoutLibrary.save(keys.layout, as: name)
        toast(T("Раскладка сохранена", "The layout is saved"))
    }
    private func use(_ name: String) {
        guard let l = LayoutLibrary.load(name) else { return }
        if !keys.layout.isEmpty, !LayoutLibrary.contains(keys.layout) { LayoutLibrary.save(keys.layout, as: game.name + T(" (прежняя)", " (previous)")) }
        game.config.save(l)
        var p = profile
        p.keyboardType = 0
        p.showKeyboard = true
        apply(p)
    }

    // MARK: hardware and system keyboards

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !handle(presses, 0) { super.pressesBegan(presses, with: event) }
    }
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !handle(presses, 2) { super.pressesEnded(presses, with: event) }
    }
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !handle(presses, 2) { super.pressesCancelled(presses, with: event) }
    }
    private func handle(_ presses: Set<UIPress>, _ type: Int) -> Bool {
        guard !forms.isCovering, !typing else { return false }
        var used = false
        for p in presses {
            guard let k = p.key, let code = GamePad.code(for: k) else { continue }
            used = true
            if code == PhoneKey.menu { if type == 0 { openMenu() } } else { session.post(type, code) }
        }
        return used
    }

    // The system keyboard is only shown when it was asked for in the menu
    override var inputView: UIView? { typing ? nil : UIView(frame: .zero) }
    override var inputAccessoryView: UIView? { nil }
    var hasText: Bool { true }
    var autocorrectionType: UITextAutocorrectionType { get { .no } set {} }
    var autocapitalizationType: UITextAutocapitalizationType { get { .none } set {} }
    func insertText(_ text: String) {
        guard typing else { return }
        for u in text.utf16 { type(u == 10 ? PhoneKey.fire : Int(u)) }
    }
    func deleteBackward() { if typing { type(PhoneKey.clear) } }
    private func type(_ code: Int) {
        session.post(0, code)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.session.post(2, code) }
    }
}
