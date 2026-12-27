import SwiftUI
import UIKit

private let russian = ["ru", "uk", "be", "kk", "ky", "uz", "tg"].contains(Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "")

/// The interface has two languages; both texts live next to each other in the code.
func T(_ ru: String, _ en: String) -> String { russian ? ru : en }

extension UIColor {
    convenience init(rgb: Int, alpha: CGFloat = 1) {
        self.init(red: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }
    var rgb: Int {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((max(0, min(1, v)) * 255).rounded()) }
        return byte(r) << 16 | byte(g) << 8 | byte(b)
    }
}

extension Binding where Value == Int {
    /// An 0xRRGGBB number as a colour for ColorPicker
    var color: Binding<Color> {
        Binding<Color>(get: { Color(UIColor(rgb: wrappedValue)) }, set: { wrappedValue = UIColor($0).rgb })
    }
}

extension String {
    /// A name that is safe as a folder name and inside a class path
    var fileName: String {
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|;").union(.controlCharacters)
        let s = components(separatedBy: bad).joined(separator: "_").trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return s.isEmpty ? "app" : String(s.prefix(80))
    }
}

enum Folders {
    static let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    static let apps = make("apps"), data = make("data"), configs = make("configs"), templates = make("templates")
    static let soundbanks = make("soundbanks"), skins = make("skins"), files = make("files"), layouts = make("layouts")
    static let log = documents.appendingPathComponent("log.txt")

    private static func make(_ name: String) -> URL {
        let url = documents.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    static func list(_ dir: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

/// Settings of the whole application, kept in UserDefaults.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    @Published var theme: Int { didSet { d.set(theme, forKey: "theme"); applyTheme() } }
    @Published var grid: Bool { didSet { d.set(grid, forKey: "grid") } }
    @Published var sort: Int { didSet { d.set(sort, forKey: "sort") } }
    @Published var vibration: Bool { didSet { d.set(vibration, forKey: "vibration") } }
    @Published var keepAwake: Bool { didSet { d.set(keepAwake, forKey: "keepAwake") } }
    @Published var silentSwitch: Bool { didSet { d.set(silentSwitch, forKey: "silentSwitch") } }
    @Published var volume: Double { didSet { d.set(volume, forKey: "volume"); jl_audio_set_volume(Float(volume)) } }
    @Published var defaultTemplate: String { didSet { d.set(defaultTemplate, forKey: "defaultTemplate") } }
    @Published var gameLanguage: String { didSet { d.set(gameLanguage, forKey: "gameLanguage") } }
    @Published var pad: [String: Int] { didSet { d.set(pad, forKey: "pad") } }

    private init() {
        d.register(defaults: ["grid": true, "vibration": true, "keepAwake": true, "volume": 1.0])
        theme = d.integer(forKey: "theme")
        grid = d.bool(forKey: "grid")
        sort = d.integer(forKey: "sort")
        vibration = d.bool(forKey: "vibration")
        keepAwake = d.bool(forKey: "keepAwake")
        silentSwitch = d.bool(forKey: "silentSwitch")
        volume = d.double(forKey: "volume")
        defaultTemplate = d.string(forKey: "defaultTemplate") ?? ""
        gameLanguage = d.string(forKey: "gameLanguage") ?? ""
        pad = d.dictionary(forKey: "pad") as? [String: Int] ?? [:]
    }

    func applyTheme() {
        let style: UIUserInterfaceStyle = theme == 1 ? .light : theme == 2 ? .dark : .unspecified
        for w in Self.windows { w.overrideUserInterfaceStyle = style }
    }

    static var windows: [UIWindow] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
    }
    static var topController: UIViewController? {
        var c = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let next = c?.presentedViewController, !next.isBeingDismissed { c = next }
        return c
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}
