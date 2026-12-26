import SwiftUI
import UIKit

struct Midlet: Codable, Equatable, Hashable {
    var name: String, icon: String, className: String
}

struct Game: Codable, Identifiable, Equatable {
    var id: String               // folder name
    var name: String
    var vendor: String
    var version: String
    var added: Date
    var midlets: [Midlet]
    var played: Date?

    var folder: URL { Folders.apps.appendingPathComponent(id, isDirectory: true) }
    var jar: URL { folder.appendingPathComponent("app.jar") }
    var jad: URL { folder.appendingPathComponent("app.jad") }
    var iconURL: URL { folder.appendingPathComponent("icon.png") }
    var data: URL { Folders.data.appendingPathComponent(id, isDirectory: true) }
    var config: ConfigFolder { .game(id) }
}

/// Attributes of a manifest or a JAD file.
struct Manifest {
    private(set) var values: [String: String] = [:]
    subscript(_ key: String) -> String? { values[key.lowercased()] }

    init(_ data: Data) {
        let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251) ?? String(decoding: data, as: UTF8.self)
        var key: String?
        for raw in text.replacingOccurrences(of: "\u{FEFF}", with: "").components(separatedBy: .newlines) where !raw.isEmpty {
            if raw.hasPrefix(" "), let k = key { values[k]! += raw.dropFirst(); continue }
            guard let colon = raw.firstIndex(of: ":") else { continue }
            key = raw[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            values[key!] = raw[raw.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
    }

    var midlets: [Midlet] {
        (1...64).compactMap { i -> Midlet? in
            guard let v = self["MIDlet-\(i)"] else { return nil }
            let p = v.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let cls = p.last, !cls.isEmpty else { return nil }
            return Midlet(name: p[0], icon: p.count > 2 ? p[1] : "", className: cls)
        }
    }

    /// Screen size the game was drawn for, when its author left a hint
    var screenSize: (Int, Int)? {
        for key in ["Nokia-MIDlet-Original-Display-Size", "MIDlet-Screen-Size", "MIDxlet-Resolution", "Nokia-MIDlet-Target-Display-Size"] {
            if let v = self[key], let s = Manifest.size(in: v) { return s }
        }
        return nil
    }

    /// Finds "240x320" or "240,320" among the usual phone resolutions
    static func size(in text: String) -> (Int, Int)? {
        guard let re = try? NSRegularExpression(pattern: "(?<!\\d)(\\d{3})\\s*[xXхХ*,_-]\\s*(\\d{3})(?!\\d)") else { return nil }
        for m in re.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let a = Range(m.range(at: 1), in: text), let b = Range(m.range(at: 2), in: text), let w = Int(text[a]), let h = Int(text[b]) else { continue }
            if Profile.sizes.contains(where: { $0 == (w, h) }) || (w, h) == (416, 352) || (w, h) == (640, 360) || (w, h) == (400, 240) { return (w, h) }
        }
        return nil
    }
}

func readZip(_ jar: URL, _ name: String) -> Data? {
    var n: Int32 = 0
    guard let p = jl_zip_read(jar.path, name, &n) else { return nil }
    defer { free(p) }
    return Data(bytes: p, count: Int(n))
}

/// What the user is asked when the game is already there.
struct PendingInstall: Identifiable {
    let id = UUID()
    let game: Game, installed: Game
    let jar: URL, jad: URL?
}

@MainActor
final class Library: ObservableObject {
    static let shared = Library()
    @Published var games: [Game] = []
    @Published var message: String?
    @Published var pending: PendingInstall?
    @Published var busy = false
    private var icons: [String: UIImage] = [:]
    private var queue: [PendingInstall] = []

    private init() { reload() }

    func reload() {
        games = Folders.list(Folders.apps).compactMap { id in
            let url = Folders.apps.appendingPathComponent(id).appendingPathComponent("info.json")
            guard let d = try? Data(contentsOf: url), var g = try? JSONDecoder().decode(Game.self, from: d) else { return nil }
            g.id = id
            return FileManager.default.fileExists(atPath: g.jar.path) ? g : nil
        }
        installDropped()
    }

    func sorted(_ order: Int, search: String) -> [Game] {
        let list = search.isEmpty ? games : games.filter { $0.name.localizedCaseInsensitiveContains(search) || $0.vendor.localizedCaseInsensitiveContains(search) }
        func byName(_ a: Game, _ b: Game) -> Bool { a.name.localizedStandardCompare(b.name) == .orderedAscending }
        switch order {
        case 1: return list.sorted { $0.added > $1.added }
        case 2: return list.sorted { $0.vendor == $1.vendor ? byName($0, $1) : $0.vendor.localizedStandardCompare($1.vendor) == .orderedAscending }
        case 3: return list.sorted { ($0.played ?? .distantPast) > ($1.played ?? .distantPast) }
        default: return list.sorted(by: byName)
        }
    }

    func icon(_ g: Game) -> UIImage? {
        if let i = icons[g.id] { return i }
        guard let i = UIImage(contentsOfFile: g.iconURL.path) else { return nil }
        icons[g.id] = i
        return i
    }

    // MARK: installing

    /// JAR files that were put into the application's folder with Files or a computer
    private func installDropped() {
        let files = Folders.list(Folders.documents).filter { ["jar", "jad"].contains(($0 as NSString).pathExtension.lowercased()) }
        guard !files.isEmpty else { return }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        let moved = files.compactMap { name -> URL? in
            let to = temp.appendingPathComponent(name)
            return (try? FileManager.default.moveItem(at: Folders.documents.appendingPathComponent(name), to: to)) != nil ? to : nil
        }
        install(moved)
    }

    func install(_ urls: [URL]) {
        // Copies first: access to files of other applications ends with this call
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        var jars: [URL] = [], jads: [URL] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let to = temp.appendingPathComponent(url.lastPathComponent)
            do {
                var failure: NSError?, copied: Error?
                NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &failure) { from in
                    do { try FileManager.default.copyItem(at: from, to: to) } catch { copied = error }
                }
                if let e = failure ?? copied { throw e }
                if to.pathExtension.lowercased() == "jad" { jads.append(to) } else { jars.append(to) }
            } catch { message = error.localizedDescription }
        }
        for jar in jars {
            let jad = jads.first { j in
                guard let d = try? Data(contentsOf: j) else { return false }
                let ref = (Manifest(d)["MIDlet-Jar-URL"] ?? "") as NSString
                return ref.lastPathComponent.lowercased() == jar.lastPathComponent.lowercased() || j.deletingPathExtension().lastPathComponent == jar.deletingPathExtension().lastPathComponent
            }
            if let j = jad { jads.removeAll { $0 == j } }
            prepare(jar, jad)
        }
        for jad in jads { download(jad) }
    }

    /// A JAD without its JAR: the address of the JAR is inside
    private func download(_ jad: URL) {
        guard let d = try? Data(contentsOf: jad), let ref = Manifest(d)["MIDlet-Jar-URL"], let url = URL(string: ref), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            message = T("Вместе с JAD-файлом выбери и его JAR.", "Select the JAR together with its JAD.")
            return
        }
        busy = true
        URLSession.shared.downloadTask(with: url) { file, _, error in
            let to = jad.deletingPathExtension().appendingPathExtension("jar")
            if let file = file { try? FileManager.default.moveItem(at: file, to: to) }
            DispatchQueue.main.async {
                self.busy = false
                if file != nil { self.prepare(to, jad) } else { self.message = error?.localizedDescription }
            }
        }.resume()
    }

    private func prepare(_ jar: URL, _ jad: URL?) {
        guard let raw = readZip(jar, "META-INF/MANIFEST.MF") ?? jad.flatMap({ try? Data(contentsOf: $0) }) else {
            message = T("«\(jar.lastPathComponent)» не похож на Java-игру: в нём нет манифеста.", "“\(jar.lastPathComponent)” is not a Java game: it has no manifest.")
            return
        }
        let m = Manifest(raw), j = jad.flatMap { try? Data(contentsOf: $0) }.map { Manifest($0) }
        let midlets = m.midlets.isEmpty ? j?.midlets ?? [] : m.midlets
        guard !midlets.isEmpty else {
            message = T("В «\(jar.lastPathComponent)» нет мидлета.", "There is no MIDlet in “\(jar.lastPathComponent)”.")
            return
        }
        let file = jar.deletingPathExtension().lastPathComponent
        let name = [j?["MIDlet-Name"], m["MIDlet-Name"], midlets[0].name].compactMap { $0 }.first { !$0.isEmpty } ?? file
        var g = Game(id: name.fileName, name: name, vendor: j?["MIDlet-Vendor"] ?? m["MIDlet-Vendor"] ?? "", version: j?["MIDlet-Version"] ?? m["MIDlet-Version"] ?? "", added: Date(), midlets: midlets)
        if let old = games.first(where: { $0.name == g.name && $0.vendor == g.vendor }) {
            queue.append(PendingInstall(game: g, installed: old, jar: jar, jad: jad))
            nextPending()
            return
        }
        g.id = freeId(g.id)
        finish(g, jar, jad)
    }

    private func nextPending() { if pending == nil, !queue.isEmpty { pending = queue.removeFirst() } }

    func resolve(_ p: PendingInstall, replace: Bool?) {
        pending = nil
        if let replace = replace {
            var g = p.game
            if replace { g.id = p.installed.id; g.name = p.installed.name; g.played = p.installed.played } else {
                g.id = freeId(g.id)
                g.name += " " + (g.id.components(separatedBy: " ").last ?? "")
            }
            finish(g, p.jar, p.jad)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.nextPending() }
    }

    private func freeId(_ id: String) -> String {
        var n = 1, out = id
        while FileManager.default.fileExists(atPath: Folders.apps.appendingPathComponent(out).path) || FileManager.default.fileExists(atPath: Folders.data.appendingPathComponent(out).path) {
            n += 1
            out = "\(id) (\(n))"
        }
        return out
    }

    private func finish(_ g: Game, _ jar: URL, _ jad: URL?) {
        let fm = FileManager.default
        do {
            try? fm.removeItem(at: g.folder)
            try fm.createDirectory(at: g.folder, withIntermediateDirectories: true)
            try fm.createDirectory(at: g.data, withIntermediateDirectories: true)
            try fm.moveItem(at: jar, to: g.jar)
            if let jad = jad { try fm.moveItem(at: jad, to: g.jad) }
        } catch {
            message = error.localizedDescription
            return
        }
        let m = readZip(g.jar, "META-INF/MANIFEST.MF").map { Manifest($0) }
        for name in [g.midlets[0].icon, m?["MIDlet-Icon"] ?? "", "icon.png", "i.png"] where !name.isEmpty {
            if let d = readZip(g.jar, name), let i = UIImage(data: d), let png = i.pngData() { try? png.write(to: g.iconURL); break }
        }
        icons[g.id] = nil
        store(g)
        if !g.config.exists {
            let template = AppSettings.shared.defaultTemplate
            if !template.isEmpty, ConfigFolder.template(template).exists { g.config.copy(from: .template(template)) }
            var p = g.config.load()
            if let (w, h) = m?.screenSize ?? Manifest.size(in: jar.lastPathComponent) { p.width = w; p.height = h }
            g.config.save(p)
        }
    }

    func store(_ g: Game) {
        try? JSONEncoder().encode(g).write(to: g.folder.appendingPathComponent("info.json"), options: .atomic)
        if let i = games.firstIndex(where: { $0.id == g.id }) { games[i] = g } else { games.append(g) }
    }

    func rename(_ g: Game, to name: String) {
        var g = g
        g.name = name
        store(g)
    }
    func delete(_ g: Game) {
        for url in [g.folder, g.data, g.config.url] { try? FileManager.default.removeItem(at: url) }
        icons[g.id] = nil
        games.removeAll { $0.id == g.id }
    }
    func clearData(_ g: Game) {
        try? FileManager.default.removeItem(at: g.data)
        try? FileManager.default.createDirectory(at: g.data, withIntermediateDirectories: true)
    }

    // MARK: starting

    func open(_ url: URL) {
        if url.isFileURL { install([url]); return }
        // jlmod://run/<folder name>: for the Shortcuts application
        if url.host == "run", let g = games.first(where: { $0.id == url.lastPathComponent }) { play(g, g.midlets[0]) }
    }

    func play(_ g: Game, _ m: Midlet) {
        guard jl_is_running() == 0 else {
            message = T("Предыдущая игра ещё закрывается, подожди пару секунд.", "The previous game is still closing, wait a couple of seconds.")
            return
        }
        guard let top = AppSettings.topController else { return }
        var g = g
        g.played = Date()
        store(g)
        let c = GameViewController(game: g, midlet: m)
        c.modalPresentationStyle = .fullScreen
        c.modalTransitionStyle = .crossDissolve
        top.present(c, animated: true)
    }
}
