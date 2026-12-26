import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var settings: AppSettings
    @State private var search = ""
    @State private var importing = false
    @State private var sheet: Sheet?
    @State private var choosing: Game?
    @State private var deleting: Game?
    @State private var clearing: Game?

    private static var demoDone = false

    enum Sheet: Identifiable {
        case config(Game), info(Game), rename(Game), settings, templates
        var id: String {
            switch self {
            case .config(let g): return "c" + g.id
            case .info(let g): return "i" + g.id
            case .rename(let g): return "r" + g.id
            case .settings: return "s"
            case .templates: return "t"
            }
        }
    }

    static let types = ["jar", "jad"].compactMap { UTType(filenameExtension: $0) } + [.zip]

    var body: some View {
        NavigationView {
            content
                .navigationTitle("JL-Mod")
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) { menu }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button { importing = true } label: { Image(systemName: "plus") }
                            .accessibilityLabel(T("Добавить игру", "Add a game"))
                    }
                }
        }
        .navigationViewStyle(.stack)
        .overlay { if library.busy { ProgressView().padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16)) } }
        .fileImporter(isPresented: $importing, allowedContentTypes: Self.types, allowsMultipleSelection: true) { r in
            if case .success(let urls) = r { library.install(urls) }
        }
        .sheet(item: $sheet) { s in
            Group {
                switch s {
                case .config(let g): ConfigView(title: g.name, folder: g.config, onStart: { sheet = nil; after { start(g) } })
                case .info(let g): InfoView(game: g)
                case .rename(let g): RenameView(title: T("Новое название", "New name"), name: g.name) { library.rename(g, to: $0) }
                case .settings: SettingsView()
                case .templates: TemplatesView()
                }
            }
            .environmentObject(library).environmentObject(settings).tint(Color("AccentColor"))
        }
        .onAppear {
            #if targetEnvironment(simulator)
            // Used by simulator.sh to reach a screen without touches
            let d = UserDefaults.standard
            if d.string(forKey: "demo") == "settings" { after { sheet = .settings } }
            if d.string(forKey: "demo") == "config", let g = library.games.first { after { sheet = .config(g) } }
            if !Self.demoDone, let id = d.string(forKey: "autorun"), let g = library.games.first(where: { $0.id == id }) { after { library.play(g, g.midlets[0]) } }
            Self.demoDone = true
            #endif
        }
        .confirmationDialog(T("Что запустить?", "What to start?"), isPresented: has($choosing), titleVisibility: .visible, presenting: choosing) { g in
            ForEach(g.midlets, id: \.self) { m in Button(m.name.isEmpty ? m.className : m.name) { after { library.play(g, m) } } }
        }
        .alert(T("Удалить игру?", "Delete the game?"), isPresented: has($deleting), presenting: deleting) { g in
            Button(T("Удалить", "Delete"), role: .destructive) { library.delete(g) }
            Button(T("Отмена", "Cancel"), role: .cancel) {}
        } message: { g in Text(T("«\(g.name)» исчезнет вместе с сохранениями и настройками.", "“\(g.name)” will be removed with its saves and settings.")) }
        .alert(T("Очистить данные?", "Clear the data?"), isPresented: has($clearing), presenting: clearing) { g in
            Button(T("Очистить", "Clear"), role: .destructive) { library.clearData(g) }
            Button(T("Отмена", "Cancel"), role: .cancel) {}
        } message: { g in Text(T("Все сохранения «\(g.name)» пропадут.", "All saves of “\(g.name)” will be lost.")) }
        .background { // a view can show only one alert at a time, so these two live on their own
            Color.clear.alert(T("Уже установлено", "Already installed"), isPresented: has($library.pending), presenting: library.pending) { p in
                Button(T("Обновить", "Update")) { library.resolve(p, replace: true) }
                Button(T("Поставить рядом", "Keep both")) { library.resolve(p, replace: false) }
                Button(T("Отмена", "Cancel"), role: .cancel) { library.resolve(p, replace: nil) }
            } message: { p in
                Text(T("«\(p.installed.name)» \(p.installed.version) → \(p.game.version). При обновлении сохранения останутся.", "“\(p.installed.name)” \(p.installed.version) → \(p.game.version). An update keeps the saves."))
            }
        }
        .background {
            Color.clear.alert("JL-Mod", isPresented: has($library.message), presenting: library.message) { _ in Button("OK") {} } message: { Text($0) }
        }
    }

    private func has<V>(_ b: Binding<V?>) -> Binding<Bool> { Binding(get: { b.wrappedValue != nil }, set: { if !$0 { b.wrappedValue = nil } }) }
    private func after(_ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: f) }
    private func start(_ g: Game) { if g.midlets.count > 1 { choosing = g } else { library.play(g, g.midlets[0]) } }

    private var menu: some View {
        Menu {
            Picker(T("Сортировка", "Sort by"), selection: $settings.sort) {
                Label(T("По названию", "Name"), systemImage: "textformat").tag(0)
                Label(T("Сначала новые", "Date added"), systemImage: "calendar").tag(1)
                Label(T("По издателю", "Vendor"), systemImage: "building.2").tag(2)
                Label(T("Недавние", "Recently played"), systemImage: "clock").tag(3)
            }
            Picker(T("Вид", "View"), selection: $settings.grid) {
                Label(T("Сетка", "Grid"), systemImage: "square.grid.2x2").tag(true)
                Label(T("Список", "List"), systemImage: "list.bullet").tag(false)
            }
            Divider()
            Button { sheet = .templates } label: { Label(T("Профили", "Profiles"), systemImage: "slider.horizontal.3") }
            Button { sheet = .settings } label: { Label(T("Настройки", "Settings"), systemImage: "gearshape") }
        } label: { Image(systemName: "ellipsis.circle") }
            .accessibilityLabel(T("Меню", "Menu"))
    }

    @ViewBuilder private var content: some View {
        let games = library.sorted(settings.sort, search: search)
        if library.games.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: "gamecontroller").font(.system(size: 52, weight: .light)).foregroundColor(.accentColor)
                Text(T("Здесь будут игры", "Your games will be here")).font(.title3.weight(.semibold))
                Text(T("Добавь JAR-файл из «Файлов» или открой его в JL-Mod через «Поделиться».", "Add a JAR from Files, or share one to JL-Mod.")).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
                Button { importing = true } label: { Text(T("Добавить игру", "Add a game")).padding(.horizontal, 12).padding(.vertical, 4) }.buttonStyle(.borderedProminent).padding(.top, 6)
            }
            .padding(36).frame(maxWidth: 460, maxHeight: .infinity)
        } else if settings.grid {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92, maximum: 132), spacing: 14, alignment: .top)], spacing: 20) {
                    ForEach(games) { g in
                        Button { start(g) } label: {
                            VStack(spacing: 7) {
                                GameIcon(game: g, size: 72)
                                Text(g.name).font(.caption).lineLimit(2).multilineTextAlignment(.center).foregroundColor(.primary)
                            }.frame(maxWidth: .infinity).contentShape(Rectangle())
                        }.buttonStyle(.plain).contextMenu { actions(g) }
                    }
                }.padding(16)
                nothing(games)
            }.searchable(text: $search)
        } else {
            List {
                ForEach(games) { g in
                    Button { start(g) } label: {
                        HStack(spacing: 14) {
                            GameIcon(game: g, size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g.name).foregroundColor(.primary).lineLimit(1)
                                Text([g.vendor, g.version].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundColor(.secondary).lineLimit(1)
                            }
                        }
                    }
                    .contextMenu { actions(g) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button { deleting = g } label: { Label(T("Удалить", "Delete"), systemImage: "trash") }.tint(.red)
                        Button { sheet = .config(g) } label: { Label(T("Настроить", "Configure"), systemImage: "slider.horizontal.3") }.tint(.accentColor)
                    }
                }
                nothing(games)
            }.listStyle(.plain).searchable(text: $search)
        }
    }

    @ViewBuilder private func nothing(_ games: [Game]) -> some View {
        if games.isEmpty { Text(T("Ничего не нашлось", "Nothing found")).foregroundColor(.secondary).padding(.top, 40).frame(maxWidth: .infinity) }
    }

    @ViewBuilder private func actions(_ g: Game) -> some View {
        Button { start(g) } label: { Label(T("Запустить", "Start"), systemImage: "play") }
        Button { sheet = .config(g) } label: { Label(T("Настроить", "Configure"), systemImage: "slider.horizontal.3") }
        Button { sheet = .info(g) } label: { Label(T("Подробнее", "Details"), systemImage: "info.circle") }
        Button { sheet = .rename(g) } label: { Label(T("Переименовать", "Rename"), systemImage: "pencil") }
        Button { UIPasteboard.general.string = "jlmod://run/" + (g.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? g.id) } label: { Label(T("Скопировать ссылку для «Команд»", "Copy link for Shortcuts"), systemImage: "link") }
        Button(role: .destructive) { clearing = g } label: { Label(T("Очистить данные", "Clear data"), systemImage: "eraser") }
        Button(role: .destructive) { deleting = g } label: { Label(T("Удалить", "Delete"), systemImage: "trash") }
    }
}

/// Phone icons are 16 to 64 pixels wide: they are enlarged without blurring and get a quiet backdrop.
struct GameIcon: View {
    @EnvironmentObject var library: Library
    let game: Game
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous).fill(Color(.secondarySystemBackground))
            if let i = library.icon(game) {
                let big = max(i.size.width, i.size.height) >= size
                Image(uiImage: i).resizable().interpolation(big ? .high : .none).scaledToFit().padding(big ? 0 : size * 0.14)
            } else {
                Text(String(game.name.prefix(1)).uppercased()).font(.system(size: size * 0.42, weight: .semibold, design: .rounded)).foregroundColor(.accentColor)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
    }
}

struct RenameView: View {
    let title: String
    @State var name: String
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationView {
            Form { TextField(title, text: $name).focused($focused).submitLabel(.done).onSubmit(save) }
                .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(T("Отмена", "Cancel")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button(T("Готово", "Done"), action: save).disabled(clean.isEmpty) }
                }
                .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { focused = true } }
        }.navigationViewStyle(.stack)
    }
    private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private func save() {
        if !clean.isEmpty { done(clean) }
        dismiss()
    }
}

struct InfoView: View {
    let game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var share: ShareItem?

    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack(spacing: 16) {
                        GameIcon(game: game, size: 64)
                        VStack(alignment: .leading) { Text(game.name).font(.headline); Text(game.vendor).foregroundColor(.secondary) }
                    }.padding(.vertical, 4)
                }
                Section {
                    row(T("Версия", "Version"), game.version)
                    row(T("Размер", "Size"), size)
                    row(T("Экран", "Screen"), { let p = game.config.load(); return "\(p.width)×\(p.height)" }())
                    row(T("Мидлет", "MIDlet"), game.midlets.map(\.className).joined(separator: "\n"))
                    if let d = description { Text(d).font(.subheadline) }
                }
                Section {
                    Button { share = ShareItem(url: game.jar) } label: { Label(T("Поделиться JAR", "Share the JAR"), systemImage: "square.and.arrow.up") }
                    Button { share = ShareItem(url: game.data) } label: { Label(T("Выгрузить сохранения", "Export the saves"), systemImage: "tray.and.arrow.up") }
                }
            }
            .navigationTitle(T("Об игре", "Details")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("Готово", "Done")) { dismiss() } } }
            .sheet(item: $share) { ShareSheet(items: [$0.url]) }
        }.navigationViewStyle(.stack)
    }
    private func row(_ a: String, _ b: String) -> some View {
        HStack(alignment: .top) { Text(a); Spacer(); Text(b).foregroundColor(.secondary).multilineTextAlignment(.trailing) }
    }
    private var size: String {
        let n = (try? FileManager.default.attributesOfItem(atPath: game.jar.path)[.size] as? Int64) ?? 0
        return ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }
    private var description: String? { readZip(game.jar, "META-INF/MANIFEST.MF").flatMap { Manifest($0)["MIDlet-Description"] } }
}
