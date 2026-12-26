import SwiftUI
import UIKit

/// A high-level screen of the game (Form, List, TextBox, Alert or its command menu), as described by the core.
struct FormScreen {
    struct Command: Identifiable { let id: Int, label: String, long: String, type: Int }
    struct Element: Identifiable { let id: Int, text: String, image: UIImage?; var on: Bool }
    struct Item: Identifiable {
        let id: Int
        var kind = "", label = "", text = ""
        var layout = 0, look = 0, style = 0, size = 0
        var image: UIImage?
        var imageSize = CGSize.zero
        var commands: [Command] = []
        var hasDefault = false
        var choice = 0
        var elements: [Element] = []
        var max = 0, value = 0, constraints = 0, mode = 0
        var interactive = false
        var date: Date?
    }
    var id = 0
    var kind = "", title = "", ticker = ""
    var commands: [Command] = []
    var body = Item(id: 0)           // List, TextBox and Alert are a single item
    var items: [Item] = []
    var timeout = 0, skip = 0
    var text: String { body.text }

    /// Must be called on the core's thread, while the images are certainly alive.
    init?(json: Data) {
        guard let j = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        id = j["id"] as? Int ?? 0
        kind = j["kind"] as? String ?? ""
        title = j["title"] as? String ?? ""
        ticker = j["ticker"] as? String ?? ""
        commands = Self.commands(j)
        timeout = j["timeout"] as? Int ?? 0
        skip = j["skip"] as? Int ?? 0
        if kind == "form" { items = (j["items"] as? [[String: Any]] ?? []).enumerated().map { Self.item($1, $0) } } else { body = Self.item(j, 0) }
    }

    private static func commands(_ j: [String: Any]) -> [Command] {
        (j["commands"] as? [[String: Any]] ?? []).enumerated().map { i, c in
            Command(id: i, label: c["label"] as? String ?? "", long: c["long"] as? String ?? "", type: c["type"] as? Int ?? 1)
        }
    }
    private static func image(_ v: Any?) -> UIImage? {
        guard let h = (v as? NSNumber)?.int64Value, h != 0 else { return nil }
        var w: Int32 = 0, hh: Int32 = 0
        guard let px = jl_image_copy(h, &w, &hh) else { return nil }
        defer { free(px) }
        return ScreenView.image(px, Int(w), Int(hh), .first)
    }
    private static func item(_ j: [String: Any], _ index: Int) -> Item {
        var i = Item(id: index)
        func int(_ k: String) -> Int { (j[k] as? NSNumber)?.intValue ?? 0 }
        i.kind = j["kind"] as? String ?? ""
        i.label = j["label"] as? String ?? ""
        i.text = j["text"] as? String ?? ""
        i.layout = int("layout"); i.look = int("look"); i.style = int("style"); i.size = int("size")
        i.image = image(j["image"])
        i.imageSize = CGSize(width: int("w"), height: int("h"))
        i.commands = commands(j)
        i.hasDefault = int("default") != 0
        i.choice = int("choice")
        i.elements = (j["elements"] as? [[String: Any]] ?? []).enumerated().map { n, e in
            Element(id: n, text: e["text"] as? String ?? "", image: image(e["image"]), on: (e["on"] as? NSNumber)?.boolValue ?? false)
        }
        i.max = int("max"); i.value = int("value"); i.constraints = int("constraints"); i.mode = int("mode")
        i.interactive = int("interactive") != 0
        i.date = (j["time"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
        return i
    }
}

final class FormModel: ObservableObject {
    @Published var screen: FormScreen?
    @Published var menu: FormScreen?
    var post: (Int, Int, Int, Int, String?) -> Void = { _, _, _, _, _ in }
    private var alertTimer: Timer?

    var isCovering: Bool { screen != nil || menu != nil }

    func show(_ s: FormScreen) {
        switch s.kind {
        case "error": return
        case "menu": menu = s; return
        case "canvas": screen = nil; menu = nil
        default: screen = s; menu = nil
        }
        alertTimer?.invalidate()
        if s.kind == "alert", s.timeout > 0 {
            alertTimer = Timer.scheduledTimer(withTimeInterval: Double(s.timeout) / 1000, repeats: false) { [weak self] _ in
                if self?.screen?.id == s.id { self?.post(18, s.id, 0, 0, nil) }
            }
        }
    }
    func command(_ s: FormScreen, _ c: FormScreen.Command) {
        menu = nil
        post(10, s.id, c.id, 0, nil)
    }
}

struct FormHost: View {
    @ObservedObject var model: FormModel

    var body: some View {
        ZStack {
            if let s = model.screen {
                if s.kind == "alert" { AlertScreen(s: s, model: model) } else { FullScreen(s: s, model: model).id(s.id) }
            }
            if let m = model.menu { CommandMenu(s: m, model: model) }
        }.tint(Color("AccentColor"))
    }
}

/// Commands of a canvas, at the bottom like the menu of a phone.
private struct CommandMenu: View {
    let s: FormScreen
    @ObservedObject var model: FormModel
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { model.menu = nil }
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(s.commands.dropFirst(s.skip)) { c in
                            Button { model.command(s, c) } label: { Text(c.long.isEmpty ? c.label : c.long).frame(maxWidth: .infinity).padding(.vertical, 15).contentShape(Rectangle()) }
                            Divider()
                        }
                    }
                }.frame(maxHeight: min(CGFloat(max(1, s.commands.count - s.skip)) * 52, 360))
                Button { model.menu = nil } label: { Text(T("Закрыть", "Close")).fontWeight(.semibold).frame(maxWidth: .infinity).padding(.vertical, 15).contentShape(Rectangle()) }
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .frame(maxWidth: 440).padding(12)
        }
    }
}

private struct AlertScreen: View {
    let s: FormScreen
    @ObservedObject var model: FormModel
    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 14) {
                if !s.title.isEmpty { Text(s.title).font(.headline) }
                if let i = s.body.image { Image(uiImage: i).resizable().interpolation(.none).scaledToFit().frame(maxWidth: 160, maxHeight: 120) }
                ScrollView { Text(s.text).frame(maxWidth: .infinity) }.frame(maxHeight: min(CGFloat(s.text.count) / 26 * 22 + 44, 300))
                if s.body.max > 0 { ProgressView(value: Double(min(s.body.value, s.body.max)), total: Double(s.body.max)) }
                HStack(spacing: 10) {
                    if s.commands.isEmpty {
                        Button { model.post(18, s.id, 0, 0, nil) } label: { Text("OK").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                    }
                    ForEach(s.commands) { c in Button { model.command(s, c) } label: { Text(c.label.isEmpty ? "OK" : c.label).frame(maxWidth: .infinity) }.buttonStyle(.bordered) }
                }.controlSize(.large)
            }
            .padding(20).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .frame(maxWidth: 340).padding(24)
        }
    }
}

private struct FullScreen: View {
    let s: FormScreen
    @ObservedObject var model: FormModel
    private static let leading: Set<Int> = [2, 3, 6, 7]     // BACK, CANCEL, STOP, EXIT

    var body: some View {
        let back = s.commands.first { Self.leading.contains($0.type) }
        let rest = s.commands.filter { $0.id != back?.id }
        VStack(spacing: 0) {
            HStack {
                HStack { if let b = back { Button(b.label) { model.command(s, b) } } }.frame(maxWidth: .infinity, alignment: .leading)
                Text(s.title).font(.headline).lineLimit(1).layoutPriority(1)
                HStack {
                    if rest.count == 1 { Button(rest[0].label) { model.command(s, rest[0]) } } else if rest.count > 1 {
                        Menu { ForEach(rest) { c in Button(c.long.isEmpty ? c.label : c.long) { model.command(s, c) } } } label: { Text(T("Меню", "Menu")) }
                    }
                }.frame(maxWidth: .infinity, alignment: .trailing)
            }.padding(.horizontal, 16).frame(height: 48).background(Color(.secondarySystemBackground).ignoresSafeArea(edges: .top))
            if !s.ticker.isEmpty { Text(s.ticker).font(.footnote).lineLimit(1).padding(.vertical, 6).frame(maxWidth: .infinity).background(Color(.tertiarySystemBackground)) }
            switch s.kind {
            case "list": list
            case "textbox":
                TextEditor(text: model.boxText(s.id)).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity).disabled(s.body.constraints & 0x20000 != 0)
            default: form
            }
        }.background(Color(.systemBackground).ignoresSafeArea())
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(s.body.elements) { e in
                    Button {
                        if s.body.choice != 3 { model.toggle(element: e.id, in: nil) }
                        model.post(12, s.id, e.id, s.body.choice == 2 ? (e.on ? 0 : 1) : 1, nil)
                    } label: { ElementRow(e: e, choice: s.body.choice).padding(.horizontal, 16).padding(.vertical, 12) }
                    Divider().padding(.leading, 16)
                }
            }
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(s.items) { i in ItemView(s: s, i: i, model: model) }
            }.padding(16).frame(maxWidth: 640)
        }
    }
}

private struct ElementRow: View {
    let e: FormScreen.Element
    let choice: Int
    var body: some View {
        HStack(spacing: 12) {
            if let i = e.image { Image(uiImage: i).resizable().interpolation(.none).scaledToFit().frame(maxWidth: 40, maxHeight: 40) }
            Text(e.text).foregroundColor(.primary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            if choice == 2 { Image(systemName: e.on ? "checkmark.square.fill" : "square").foregroundColor(e.on ? .accentColor : .secondary) }
            if choice == 1 || choice == 4 { Image(systemName: e.on ? "largecircle.fill.circle" : "circle").foregroundColor(e.on ? .accentColor : .secondary) }
        }.contentShape(Rectangle())
    }
}

extension FormModel {
    /// Text of a TextBox; every change goes to the game.
    func boxText(_ id: Int) -> Binding<String> {
        Binding(get: { self.screen?.body.text ?? "" }, set: { new in
            guard let body = self.screen?.body, self.screen?.id == id else { return }
            let v = body.max > 0 ? String(new.prefix(body.max)) : new
            guard v != body.text else { return }
            self.screen!.body.text = v
            self.post(14, id, 0, 0, v)
        })
    }
    func set(_ s: FormScreen, _ i: Int, _ change: (inout FormScreen.Item) -> Void) {
        guard screen?.id == s.id, i < screen!.items.count else { return }
        change(&screen!.items[i])
    }
    /// Shows the new choice at once; the game is told by the caller. `item` is nil for a List.
    func toggle(element: Int, in item: Int?) {
        guard screen != nil else { return }
        func change(_ i: inout FormScreen.Item) {
            for n in i.elements.indices {
                if i.choice == 2 { if n == element { i.elements[n].on.toggle() } } else { i.elements[n].on = n == element }
            }
        }
        if let item = item { if item < screen!.items.count { change(&screen!.items[item]) } } else { change(&screen!.body) }
    }
}

private struct ItemView: View {
    let s: FormScreen
    let i: FormScreen.Item
    @ObservedObject var model: FormModel
    @State private var dragging = false

    private var alignment: Alignment { i.layout & 3 == 3 ? .center : i.layout & 3 == 2 ? .trailing : .leading }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !i.label.isEmpty { Text(i.label).font(.subheadline.weight(.semibold)).foregroundColor(.secondary) }
            content.frame(maxWidth: .infinity, alignment: alignment)
        }
        .contextMenu {
            if !i.commands.isEmpty { ForEach(i.commands) { c in Button(c.long.isEmpty ? c.label : c.long) { model.post(11, s.id, i.id, c.id, nil) } } }
        }
        if i.commands.count > (i.hasDefault ? 1 : 0), !(i.commands.count == 1 && i.hasDefault), i.kind != "string" || i.look == 0 {
            // Without a joystick a long press alone would be hard to discover
            Menu(T("Действия", "Actions")) { ForEach(i.commands) { c in Button(c.long.isEmpty ? c.label : c.long) { model.post(11, s.id, i.id, c.id, nil) } } }.font(.footnote)
        }
    }

    private func fire() {
        if i.hasDefault { model.post(11, s.id, i.id, -1, nil) } else if i.commands.count == 1 { model.post(11, s.id, i.id, 0, nil) }
    }

    @ViewBuilder private var content: some View {
        switch i.kind {
        case "string":
            if i.look == 2 { Button(action: fire) { Text(i.text) }.buttonStyle(.bordered) } else if i.look == 1 { Button(action: fire) { Text(i.text).underline() } } else {
                Text(i.text).font(font).underline(i.style & 4 != 0).multilineTextAlignment(alignment == .center ? .center : alignment == .trailing ? .trailing : .leading)
                    .onTapGesture { fire() }
            }
        case "image":
            if let img = i.image { picture(img).onTapGesture { fire() }.accessibilityLabel(i.text) } else { Text(i.text) }
        case "custom":
            if let img = i.image {
                picture(img).gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    pointer(dragging ? 1 : 0, g.location)
                    dragging = true
                }.onEnded { g in
                    dragging = false
                    pointer(2, g.location)
                    if !i.commands.isEmpty, abs(g.translation.width) + abs(g.translation.height) < 10 { fire() }
                })
            }
        case "spacer": Color.clear.frame(height: CGFloat(i.imageSize.height))
        case "gauge": gauge
        case "date": date
        case "choice": choice
        case "text": field
        default: EmptyView()
        }
    }

    private var font: Font {
        var f: Font = i.size == 8 ? .footnote : i.size == 16 ? .title3 : .body
        if i.style & 1 != 0 { f = f.bold() }
        if i.style & 2 != 0 { f = f.italic() }
        return f
    }
    private var zoom: CGFloat { 1.5 }
    private func picture(_ img: UIImage) -> some View {
        Image(uiImage: img).resizable().interpolation(.none).aspectRatio(contentMode: .fit).frame(maxWidth: img.size.width * zoom)
    }
    private func pointer(_ kind: Int, _ p: CGPoint) {
        guard let img = i.image else { return }
        let shown = min(img.size.width * zoom, UIScreen.main.bounds.width - 32), k = img.size.width / max(1, shown)
        let x = max(0, min(Int(p.x * k), Int(img.size.width) - 1)), y = max(0, min(Int(p.y * k), Int(img.size.height) - 1))
        model.post(17, s.id, i.id | kind << 16, x << 16 | y, nil)
    }

    @ViewBuilder private var gauge: some View {
        let top = max(1, i.max)
        if i.interactive {
            HStack {
                Slider(value: Binding(get: { Double(min(i.value, top)) }, set: { v in
                    let n = Int(v.rounded())
                    if n != i.value { model.set(s, i.id) { $0.value = n }; model.post(15, s.id, i.id, n, nil) }
                }), in: 0...Double(top), step: 1)
                Text("\(i.value)").monospacedDigit().foregroundColor(.secondary).frame(minWidth: 34, alignment: .trailing)
            }
        } else if i.max < 0 { ProgressView() } else { ProgressView(value: Double(min(max(i.value, 0), top)), total: Double(top)) }
    }

    private var date: some View {
        DatePicker("", selection: Binding(get: { i.date ?? Date() }, set: { d in
            model.set(s, i.id) { $0.date = d }
            model.post(16, s.id, i.id, 0, String(Int64(d.timeIntervalSince1970 * 1000)))
        }), displayedComponents: i.mode == 1 ? [.date] : i.mode == 2 ? [.hourAndMinute] : [.date, .hourAndMinute]).labelsHidden()
    }

    @ViewBuilder private var choice: some View {
        if i.choice == 4 {
            Menu {
                ForEach(i.elements) { e in Button { pick(e) } label: { if e.on { Label(e.text, systemImage: "checkmark") } else { Text(e.text) } } }
            } label: {
                HStack { Text(i.elements.first { $0.on }?.text ?? ""); Spacer(); Image(systemName: "chevron.up.chevron.down").font(.caption) }
                    .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            }
        } else {
            VStack(spacing: 0) {
                ForEach(i.elements) { e in
                    Button { pick(e) } label: { ElementRow(e: e, choice: i.choice).padding(12) }
                    if e.id < i.elements.count - 1 { Divider().padding(.leading, 12) }
                }
            }.background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
    }
    private func pick(_ e: FormScreen.Element) {
        let on = i.choice == 2 ? !e.on : true
        model.toggle(element: e.id, in: i.id)
        model.post(13, s.id, i.id, e.id << 1 | (on ? 1 : 0), nil)
    }

    @ViewBuilder private var field: some View {
        let text = Binding(get: { i.text }, set: { v in
            let t = i.max > 0 ? String(v.prefix(i.max)) : v
            guard t != i.text else { return }
            model.set(s, i.id) { $0.text = t }
            model.post(14, s.id, i.id, 0, t)
        })
        Group {
            if i.constraints & 0x10000 != 0 { SecureField("", text: text) } else { TextField("", text: text) }
        }
        .keyboardType([.default, .emailAddress, .numbersAndPunctuation, .phonePad, .URL, .decimalPad][min(5, i.constraints & 0xFFFF)])
        .autocapitalization(.none).disableAutocorrection(true).disabled(i.constraints & 0x20000 != 0)
        .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
