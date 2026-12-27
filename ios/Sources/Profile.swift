import Foundation

/// Settings of one game. The JSON keys are the ones JL-Mod writes, so its config.json files can be imported.
struct Profile: Equatable {
    var width = 240, height = 320
    var background = 0x101216
    var skin = ""
    var scaleRatio = 100
    var orientation = 0          // 0 system, 1 any, 2 portrait, 3 landscape
    var scaleType = 1            // 0 as is, 1 fit, 2 fill
    var gravity = 1              // 0 left, 1 top, 2 centre, 3 right, 4 bottom
    var padding = 0
    var filter = Filter.sharp.rawValue
    var immediate = false
    var scale3D = 1
    var showFps = false
    var fpsLimit = 0
    var forceFullscreen = false
    var fontSmall = 18, fontMedium = 22, fontLarge = 26
    var fontAA = true
    var touch = true
    var showKeyboard = true
    var keyboardType = 3         // 0 own, 1 phone, 2 phone with arrows, 3 digits + arrows, 4 arrows + digits, 5 digits, 6 arrows
    var keyScale = 100           // percent of the size that fits by itself
    var keyShape = 2             // 0 oval, 1 rectangle, 2 rounded
    var keyAlpha = 150
    var keyOpaque = true         // full opacity while the keyboard does not cover the game
    var keyFeedback = true
    var keyHideDelay = 0
    var keyBack = 0x3A3F4A, keyText = 0xFFFFFF, keyBackPressed = 0x4C9DB0, keyTextPressed = 0xFFFFFF, keyOutline = 0x565D6B
    var keyCodes = 0             // 0 default, 1 Siemens, 2 Motorola, 3 own
    var customKeys = ""          // "-6=-21,-7=-22"
    var soundBank = ""
    var properties = Profile.defaultProperties
    var skipResume = false
    var language = ""            // "ru-RU"; empty: the common choice

    enum Filter: Int, CaseIterable, Identifiable {
        case pixel, smooth, sharp, lcd, crt, scale2x
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .pixel: return T("Без фильтра", "None")
            case .smooth: return T("Сглаживание", "Smooth")
            case .sharp: return T("Чёткие пиксели", "Sharp pixels")
            case .lcd: return T("ЖК-экран телефона", "Phone LCD")
            case .crt: return T("ЭЛТ", "CRT")
            case .scale2x: return "Scale2x"
            }
        }
    }

    static let defaultProperties = """
    microedition.configuration: CLDC-1.1
    microedition.profiles: MIDP-2.0
    microedition.encoding: ISO-8859-1
    microedition.platform: Nokia 6233
    microedition.io.file.FileConnection.version: 1.0
    microedition.m3g.version: 1.1
    microedition.media.version: 1.0
    microedition.pim.version: 1.0
    supports.mixing: true
    supports.audio.capture: false
    supports.video.capture: false
    supports.recording: false
    com.siemens.OSVersion: 11
    device.imei: 000000000000000
    com.siemens.IMEI: 000000000000000
    com.sonyericsson.imei: IMEI 00460101-501594-5-00
    com.nokia.mid.ui.DirectGraphics.PIXEL_FORMAT: 565
    """

    static let sizes = [(128, 128), (128, 160), (132, 176), (176, 208), (176, 220), (208, 208), (240, 240), (240, 320), (240, 400), (320, 240), (352, 416), (360, 640), (480, 640), (480, 800)]

    /// "key: value" lines for the emulator core
    func launchProperties(jad: String?) -> String {
        let code = GameLanguage.resolve(language), parts = code.components(separatedBy: "-")
        // The properties written by the user come later and win
        var out = ["microedition.locale: \(code)", "user.language: \(parts[0])", "user.region: \(parts.count > 1 ? parts[1] : "")"]
        out += properties.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        func add(_ k: String, _ v: Any) { out.append("jl.\(k): \(v)") }
        add("screen.width", width); add("screen.height", height)
        add("font.small", fontSmall); add("font.medium", fontMedium); add("font.large", fontLarge); add("font.aa", fontAA ? 1 : 0)
        add("fps", fpsLimit); add("touch", touch ? 1 : 0); add("fullscreen", forceFullscreen ? 1 : 0)
        add("menu.label", T("Меню", "Menu"))
        add("immediate", immediate ? 1 : 0); add("skip.resume", skipResume ? 1 : 0)
        add("keys.layout", keyCodes); if keyCodes == 3 { add("keys.custom", customKeys) }
        add("files.dir", Folders.files.path); add("render3d.scale", scale3D)
        if let jad = jad { add("jad", jad) }
        return out.joined(separator: "\n")
    }
}

extension Profile: Codable {
    enum CodingKeys: String, CodingKey {
        case width = "ScreenWidth", height = "ScreenHeight", background = "ScreenBackgroundColor", skin = "ScreenBackgroundImage"
        case scaleRatio = "ScreenScaleRatio", orientation = "Orientation", scaleType = "ScreenScaleType", gravity = "ScreenGravity"
        case padding = "ScreenPadding", screenFilter = "ScreenFilter", filter = "IosFilter", immediate = "ImmediateMode", scale3D = "Ios3DScale"
        case showFps = "ShowFps", fpsLimit = "FpsLimit", forceFullscreen = "ForceFullscreen"
        case fontSmall = "FontSizeSmall", fontMedium = "FontSizeMedium", fontLarge = "FontSizeLarge", fontAA = "FontAntiAlias"
        case touch = "TouchInput", showKeyboard = "ShowKeyboard", keyboardType = "VirtualKeyboardType", keyShape = "ButtonShape"
        case keyAlpha = "VirtualKeyboardAlpha", keyOpaque = "VirtualKeyboardForceOpacity", keyFeedback = "VirtualKeyboardFeedback"
        case keyHideDelay = "VirtualKeyboardDelay", keyBack = "VirtualKeyboardColorBackground", keyBackPressed = "VirtualKeyboardColorBackgroundSelected"
        case keyText = "VirtualKeyboardColorForeground", keyTextPressed = "VirtualKeyboardColorForegroundSelected", keyOutline = "VirtualKeyboardColorOutline"
        case keyScale = "IosKeyScale", keyCodes = "Layout", customKeys = "IosCustomKeys", soundBank = "SoundBank", properties = "SystemProperties", skipResume = "SkipResumeCall", language = "IosLanguage"
    }

    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<V: Decodable>(_ k: CodingKeys, _ v: inout V) { if let x = try? c.decode(V.self, forKey: k) { v = x } }
        get(.width, &width); get(.height, &height); get(.background, &background); get(.skin, &skin)
        get(.scaleRatio, &scaleRatio); get(.orientation, &orientation); get(.scaleType, &scaleType); get(.gravity, &gravity)
        get(.padding, &padding); get(.immediate, &immediate); get(.scale3D, &scale3D)
        get(.showFps, &showFps); get(.fpsLimit, &fpsLimit); get(.forceFullscreen, &forceFullscreen)
        get(.fontSmall, &fontSmall); get(.fontMedium, &fontMedium); get(.fontLarge, &fontLarge); get(.fontAA, &fontAA)
        get(.touch, &touch); get(.showKeyboard, &showKeyboard); get(.keyboardType, &keyboardType); get(.keyShape, &keyShape); get(.keyScale, &keyScale)
        get(.keyAlpha, &keyAlpha); get(.keyOpaque, &keyOpaque); get(.keyFeedback, &keyFeedback)
        get(.keyHideDelay, &keyHideDelay); get(.keyBack, &keyBack); get(.keyBackPressed, &keyBackPressed)
        get(.keyText, &keyText); get(.keyTextPressed, &keyTextPressed); get(.keyOutline, &keyOutline)
        get(.keyCodes, &keyCodes); get(.customKeys, &customKeys); get(.soundBank, &soundBank); get(.properties, &properties); get(.skipResume, &skipResume); get(.language, &language)
        var smooth = false
        get(.screenFilter, &smooth)
        if smooth { filter = Filter.smooth.rawValue }
        get(.filter, &filter)
        // JL-Mod writes full paths of its own storage; the name is what matters here
        skin = (skin as NSString).lastPathComponent
        soundBank = (soundBank as NSString).lastPathComponent
        width = min(max(width, 16), 2048); height = min(max(height, 16), 2048)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(width, forKey: .width); try c.encode(height, forKey: .height); try c.encode(background, forKey: .background); try c.encode(skin, forKey: .skin)
        try c.encode(scaleRatio, forKey: .scaleRatio); try c.encode(orientation, forKey: .orientation); try c.encode(scaleType, forKey: .scaleType); try c.encode(gravity, forKey: .gravity)
        try c.encode(padding, forKey: .padding); try c.encode(filter == Filter.smooth.rawValue, forKey: .screenFilter); try c.encode(filter, forKey: .filter)
        try c.encode(immediate, forKey: .immediate); try c.encode(scale3D, forKey: .scale3D)
        try c.encode(showFps, forKey: .showFps); try c.encode(fpsLimit, forKey: .fpsLimit); try c.encode(forceFullscreen, forKey: .forceFullscreen)
        try c.encode(fontSmall, forKey: .fontSmall); try c.encode(fontMedium, forKey: .fontMedium); try c.encode(fontLarge, forKey: .fontLarge); try c.encode(fontAA, forKey: .fontAA)
        try c.encode(touch, forKey: .touch); try c.encode(showKeyboard, forKey: .showKeyboard); try c.encode(keyboardType, forKey: .keyboardType); try c.encode(keyShape, forKey: .keyShape); try c.encode(keyScale, forKey: .keyScale)
        try c.encode(keyAlpha, forKey: .keyAlpha); try c.encode(keyOpaque, forKey: .keyOpaque); try c.encode(keyFeedback, forKey: .keyFeedback)
        try c.encode(keyHideDelay, forKey: .keyHideDelay); try c.encode(keyBack, forKey: .keyBack); try c.encode(keyBackPressed, forKey: .keyBackPressed)
        try c.encode(keyText, forKey: .keyText); try c.encode(keyTextPressed, forKey: .keyTextPressed); try c.encode(keyOutline, forKey: .keyOutline)
        try c.encode(keyCodes, forKey: .keyCodes); try c.encode(customKeys, forKey: .customKeys); try c.encode(soundBank, forKey: .soundBank)
        try c.encode(properties, forKey: .properties); try c.encode(skipResume, forKey: .skipResume); try c.encode(language, forKey: .language)
    }
}

/// Reads and writes the files of a settings folder: the profile and the user's own keyboard.
struct ConfigFolder {
    let url: URL
    var exists: Bool { FileManager.default.fileExists(atPath: profileURL.path) }
    var profileURL: URL { url.appendingPathComponent("config.json") }
    var layoutURL: URL { url.appendingPathComponent("keyboard.json") }

    static func game(_ id: String) -> ConfigFolder { ConfigFolder(url: Folders.configs.appendingPathComponent(id, isDirectory: true)) }
    static func template(_ name: String) -> ConfigFolder { ConfigFolder(url: Folders.templates.appendingPathComponent(name, isDirectory: true)) }

    func load() -> Profile {
        (try? Data(contentsOf: profileURL)).flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
    }
    func save(_ p: Profile) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? e.encode(p).write(to: profileURL, options: .atomic)
    }
    func loadLayout() -> KeyLayout {
        (try? Data(contentsOf: layoutURL)).flatMap { try? JSONDecoder().decode(KeyLayout.self, from: $0) } ?? KeyLayout()
    }
    func save(_ l: KeyLayout) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try? JSONEncoder().encode(l).write(to: layoutURL, options: .atomic)
    }
    func copy(from other: ConfigFolder) {
        save(other.load())
        save(other.loadLayout())
    }
}

/// Named keyboards that any game can use.
enum LayoutLibrary {
    static var names: [String] { Folders.list(Folders.layouts).filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) } }
    private static func url(_ name: String) -> URL { Folders.layouts.appendingPathComponent(name.fileName + ".json") }
    static func exists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: url(name).path) }
    static func save(_ l: KeyLayout, as name: String) { try? JSONEncoder().encode(l).write(to: url(name), options: .atomic) }
    static func load(_ name: String) -> KeyLayout? { (try? Data(contentsOf: url(name))).flatMap { try? JSONDecoder().decode(KeyLayout.self, from: $0) } }
    static func delete(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }
    static func rename(_ name: String, to new: String) { if !exists(new) { try? FileManager.default.moveItem(at: url(name), to: url(new)) } }
    static func contains(_ l: KeyLayout) -> Bool { names.contains { load($0) == l } }
    static var freeName: String {
        var n = 1
        while exists(T("Раскладка", "Layout") + " \(n)") { n += 1 }
        return T("Раскладка", "Layout") + " \(n)"
    }
}
