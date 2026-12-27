import SwiftUI
import UniformTypeIdentifiers

/// Settings of a game or of a template, in the order JL-Mod shows them.
struct ConfigView: View {
    let title: String
    let folder: ConfigFolder
    var onStart: (() -> Void)?
    @State private var p: Profile
    @State private var saving = false
    @State private var layouts = LayoutLibrary.names
    @State private var confirmReset = false
    @State private var templates = Folders.list(Folders.templates)
    @Environment(\.dismiss) private var dismiss

    enum Pick { case skin, bank }

    init(title: String, folder: ConfigFolder, onStart: (() -> Void)? = nil) {
        self.title = title
        self.folder = folder
        self.onStart = onStart
        _p = State(initialValue: folder.load())
    }

    var body: some View {
        NavigationView {
            Form {
                language; screen; graphics; fonts; keyboard; codes; sound; system; profile
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("Готово", "Done")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if let onStart = onStart { Button { folder.save(p); onStart() } label: { Label(T("Пуск", "Start"), systemImage: "play.fill") } }
                }
            }
            .onChange(of: p) { folder.save($0) }
            .sheet(isPresented: $saving) {
                RenameView(title: T("Название профиля", "Profile name"), name: title) { name in
                    folder.save(p)
                    ConfigFolder.template(name.fileName).copy(from: folder)
                    templates = Folders.list(Folders.templates)
                }
            }
            .alert(T("Сбросить настройки?", "Reset the settings?"), isPresented: $confirmReset) {
                Button(T("Сбросить", "Reset"), role: .destructive) { p = Profile(); folder.save(KeyLayout()) }
                Button(T("Отмена", "Cancel"), role: .cancel) {}
            }
        }.navigationViewStyle(.stack)
    }

    // MARK: sections

    private var language: some View {
        Section(header: Text(T("Язык", "Language")), footer: Text(T("Сработает, если в самом JAR есть этот язык. Некоторые игры выбирают язык только в своём меню или запоминают его при первом запуске: тогда поможет «Очистить данные», но сохранения пропадут.", "Works when the JAR itself has this language. Some games only choose it in their own menu, or remember it from the first start: “Clear data” helps then, but it erases the saves."))) {
            Picker(T("Язык игры", "Game language"), selection: $p.language) {
                Text(T("Общий: ", "Common: ") + GameLanguage.name(GameLanguage.resolve(""))).tag("")
                ForEach(GameLanguage.codes, id: \.self) { Text(GameLanguage.name($0)).tag($0) }
            }
        }
    }

    private var screen: some View {
        Section(header: Text(T("Экран", "Screen")), footer: Text(T("Разрешение, под которое сделана игра. Чаще всего 240×320.", "The resolution the game was made for, usually 240×320."))) {
            HStack {
                Menu {
                    ForEach(Profile.sizes.indices, id: \.self) { i in
                        Button("\(Profile.sizes[i].0) × \(Profile.sizes[i].1)") { p.width = Profile.sizes[i].0; p.height = Profile.sizes[i].1 }
                    }
                } label: { Label(T("Размер", "Size"), systemImage: "chevron.up.chevron.down") }
                Spacer()
                NumberField(value: $p.width, range: 16...2048)
                Text("×").foregroundColor(.secondary)
                NumberField(value: $p.height, range: 16...2048)
                Button { (p.width, p.height) = (p.height, p.width) } label: { Image(systemName: "arrow.left.arrow.right") }
                    .buttonStyle(.borderless).accessibilityLabel(T("Поменять местами", "Swap"))
            }
            Picker(T("Масштаб", "Scaling"), selection: $p.scaleType) {
                Text(T("Как есть", "Original size")).tag(0)
                Text(T("Вписать", "Fit")).tag(1)
                Text(T("Растянуть", "Stretch")).tag(2)
            }
            Stepper(value: $p.scaleRatio, in: 10...400, step: 5) { value(T("Размер картинки", "Picture size"), "\(p.scaleRatio) %") }
            Picker(T("Положение", "Position"), selection: $p.gravity) {
                Text(T("Сверху", "Top")).tag(1)
                Text(T("По центру", "Centre")).tag(2)
                Text(T("Снизу", "Bottom")).tag(4)
                Text(T("Слева", "Left")).tag(0)
                Text(T("Справа", "Right")).tag(3)
            }
            Stepper(value: $p.padding, in: 0...200, step: 4) { value(T("Отступ", "Padding"), "\(p.padding)") }
            Picker(T("Поворот", "Orientation"), selection: $p.orientation) {
                Text(T("Как у системы", "System")).tag(0)
                Text(T("Портрет", "Portrait")).tag(2)
                Text(T("Альбом", "Landscape")).tag(3)
            }
            Picker(T("Фильтр", "Filter"), selection: $p.filter) { ForEach(Profile.Filter.allCases) { Text($0.title).tag($0.rawValue) } }
            ColorPicker(T("Фон", "Background"), selection: $p.background.color, supportsOpacity: false)
            filePicker(T("Фоновая картинка", "Background picture"), Folders.skins, $p.skin, .skin)
        }
    }

    private var graphics: some View {
        Section(header: Text(T("Работа игры", "Game")), footer: Text(T("Неотложная обработка убирает мерцание в некоторых играх. Пропуск startApp помогает, если игра вылетает после сворачивания.", "Immediate mode removes flicker in some games. Skipping startApp helps games that crash after being minimised."))) {
            Toggle(T("Касания экрана", "Touch input"), isOn: $p.touch)
            Toggle(T("Всегда на весь экран", "Force full screen"), isOn: $p.forceFullscreen)
            Toggle(T("Неотложная обработка", "Immediate mode"), isOn: $p.immediate)
            Toggle(T("Не вызывать startApp после паузы", "Skip startApp on resume"), isOn: $p.skipResume)
            Toggle(T("Показывать FPS", "Show FPS"), isOn: $p.showFps)
            Picker(T("Ограничить FPS", "FPS limit"), selection: $p.fpsLimit) {
                Text(T("Нет", "Off")).tag(0)
                ForEach([10, 12, 15, 20, 24, 25, 30, 40, 50, 60], id: \.self) { Text("\($0)").tag($0) }
            }
            Picker(T("Чёткость 3D", "3D resolution"), selection: $p.scale3D) { ForEach(1...4, id: \.self) { Text("\($0)×").tag($0) } }
        }
    }

    private var fonts: some View {
        Section(header: Text(T("Шрифты", "Fonts"))) {
            Stepper(value: $p.fontSmall, in: 6...96) { value(T("Малый", "Small"), "\(p.fontSmall)") }
            Stepper(value: $p.fontMedium, in: 6...96) { value(T("Средний", "Medium"), "\(p.fontMedium)") }
            Stepper(value: $p.fontLarge, in: 6...96) { value(T("Большой", "Large"), "\(p.fontLarge)") }
            Toggle(T("Сглаживание", "Anti-aliasing"), isOn: $p.fontAA)
            Button(T("Подобрать под экран", "Match the screen size")) {
                let s = Double(max(p.width, p.height)) / 320
                (p.fontSmall, p.fontMedium, p.fontLarge) = (max(8, Int(18 * s)), max(10, Int(22 * s)), max(12, Int(26 * s)))
            }
        }
    }

    private var keyboard: some View {
        Section(header: Text(T("Клавиатура", "Keyboard")), footer: Text(T("Свою раскладку можно собрать прямо в игре: меню → «Изменить раскладку».", "You can arrange the keys right in the game: menu → “Edit layout”."))) {
            Toggle(T("Показывать", "Show"), isOn: $p.showKeyboard)
            if p.showKeyboard {
                Picker(T("Раскладка", "Layout"), selection: $p.keyboardType) { ForEach(KeyLayout.types, id: \.0) { Text($0.1).tag($0.0) } }
                if p.keyboardType != 0 { KeySizeSlider(value: $p.keyScale) }
                if !layouts.isEmpty {
                    Menu(T("Мои раскладки", "My layouts")) {
                        ForEach(layouts, id: \.self) { n in
                            Button(n) { if let l = LayoutLibrary.load(n) { folder.save(l); p.keyboardType = 0 } }
                        }
                    }
                    NavigationLink(T("Управлять раскладками", "Manage layouts")) { LayoutsView(names: $layouts) }
                }
                Picker(T("Форма кнопок", "Key shape"), selection: $p.keyShape) {
                    Text(T("Овальные", "Oval")).tag(0)
                    Text(T("Прямоугольные", "Rectangular")).tag(1)
                    Text(T("Скруглённые", "Rounded")).tag(2)
                }
                VStack(alignment: .leading) {
                    value(T("Непрозрачность", "Opacity"), "\(Int((Double(p.keyAlpha) / 2.55).rounded())) %")
                    Slider(value: Binding(get: { Double(p.keyAlpha) }, set: { p.keyAlpha = Int($0) }), in: 0...255)
                }
                Toggle(T("Непрозрачная вне картинки", "Opaque outside the picture"), isOn: $p.keyOpaque)
                Toggle(T("Виброотклик", "Haptic feedback"), isOn: $p.keyFeedback)
                Picker(T("Скрывать через", "Hide after"), selection: $p.keyHideDelay) {
                    Text(T("Не скрывать", "Never")).tag(0)
                    ForEach([1000, 2000, 3000, 5000, 10000], id: \.self) { Text("\($0 / 1000) " + T("с", "s")).tag($0) }
                }
                ColorPicker(T("Кнопки", "Keys"), selection: $p.keyBack.color, supportsOpacity: false)
                ColorPicker(T("Надписи", "Labels"), selection: $p.keyText.color, supportsOpacity: false)
                ColorPicker(T("Нажатые кнопки", "Pressed keys"), selection: $p.keyBackPressed.color, supportsOpacity: false)
                ColorPicker(T("Надписи нажатых", "Pressed labels"), selection: $p.keyTextPressed.color, supportsOpacity: false)
                ColorPicker(T("Обводка", "Outline"), selection: $p.keyOutline.color, supportsOpacity: false)
            }
        }
    }

    private var codes: some View {
        Section(header: Text(T("Коды клавиш", "Key codes")), footer: Text(T("Смени, если игра для другого телефона не слушается кнопок.", "Change this if a game for another phone ignores the keys."))) {
            Picker(T("Телефон", "Phone"), selection: $p.keyCodes) {
                Text("Nokia / Sony Ericsson").tag(0)
                Text("Siemens").tag(1)
                Text("Motorola").tag(2)
                Text(T("Свои коды", "Custom")).tag(3)
            }
            if p.keyCodes == 3 { NavigationLink(T("Настроить коды", "Edit the codes")) { KeyCodesView(text: $p.customKeys) } }
        }
    }

    private var sound: some View {
        Section(header: Text(T("Звук", "Sound")), footer: Text(T("Банк SF2 или DLS меняет звучание MIDI-мелодий.", "An SF2 or DLS bank changes how MIDI music sounds."))) {
            filePicker(T("Банк инструментов", "Sound bank"), Folders.soundbanks, $p.soundBank, .bank)
        }
    }

    private var system: some View {
        Section(header: Text(T("Системные параметры", "System properties"))) {
            TextEditor(text: $p.properties).font(.system(.footnote, design: .monospaced)).frame(minHeight: 180).disableAutocorrection(true).autocapitalization(.none)
            Picker(T("Кодировка", "Encoding"), selection: encoding) {
                ForEach(["ISO-8859-1", "UTF-8", "windows-1251", "windows-1252", "ISO-8859-2", "GBK", "Shift_JIS"], id: \.self) { Text($0).tag($0) }
            }
        }
    }

    private var profile: some View {
        Section(header: Text(T("Профиль", "Profile"))) {
            if !templates.isEmpty {
                Menu(T("Загрузить профиль", "Load a profile")) {
                    ForEach(templates, id: \.self) { t in Button(t) { p = ConfigFolder.template(t).load(); folder.save(ConfigFolder.template(t).loadLayout()) } }
                }
            }
            Button(T("Сохранить как профиль", "Save as a profile")) { saving = true }
            Button(T("Сбросить настройки", "Reset the settings"), role: .destructive) { confirmReset = true }
        }
    }

    // MARK: helpers

    private func value(_ a: String, _ b: String) -> some View { HStack { Text(a); Spacer(); Text(b).foregroundColor(.secondary).monospacedDigit() } }

    private var encoding: Binding<String> {
        let key = "microedition.encoding:"
        return Binding(get: {
            p.properties.components(separatedBy: "\n").first { $0.hasPrefix(key) }?.dropFirst(key.count).trimmingCharacters(in: .whitespaces) ?? "ISO-8859-1"
        }, set: { v in
            var lines = p.properties.components(separatedBy: "\n")
            if let i = lines.firstIndex(where: { $0.hasPrefix(key) }) { lines[i] = key + " " + v } else { lines.append(key + " " + v) }
            p.properties = lines.joined(separator: "\n")
        })
    }

    private func filePicker(_ title: String, _ dir: URL, _ value: Binding<String>, _ kind: Pick) -> some View {
        Menu {
            Button(T("Стандартный", "Default")) { value.wrappedValue = "" }
            ForEach(Folders.list(dir), id: \.self) { f in Button(f) { value.wrappedValue = f } }
            Divider()
            Button { FilePicker.open(kind == .skin ? [.image] : [.item]) { if let u = $0.first { add(u, kind) } } } label: { Label(T("Добавить файл…", "Add a file…"), systemImage: "plus") }
        } label: {
            HStack {
                Text(title).foregroundColor(.primary)
                Spacer()
                Text(value.wrappedValue.isEmpty ? T("Стандартный", "Default") : value.wrappedValue).foregroundColor(.secondary).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func add(_ url: URL, _ kind: Pick) {
        let to = (kind == .skin ? Folders.skins : Folders.soundbanks).appendingPathComponent(url.lastPathComponent)
        guard (try? FileCopy.copy(url, to: to)) != nil else { return }
        if kind == .skin { p.skin = to.lastPathComponent } else { p.soundBank = to.lastPathComponent }
    }
}

/// Saved keyboards: renaming and deleting.
struct LayoutsView: View {
    @Binding var names: [String]
    @State private var renaming: TemplatesView.Name?
    var body: some View {
        List {
            ForEach(names, id: \.self) { n in
                Button { renaming = TemplatesView.Name(id: n) } label: { Text(n).foregroundColor(.primary) }
            }.onDelete { i in
                i.map { names[$0] }.forEach { LayoutLibrary.delete($0) }
                names = LayoutLibrary.names
            }
        }
        .navigationTitle(T("Мои раскладки", "My layouts"))
        .toolbar { EditButton() }
        .sheet(item: $renaming) { n in
            RenameView(title: T("Новое название", "New name"), name: n.id) { LayoutLibrary.rename(n.id, to: $0); names = LayoutLibrary.names }
        }
    }
}

struct NumberField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text)
            .keyboardType(.numberPad).multilineTextAlignment(.center).focused($focused)
            .frame(width: 58).padding(.vertical, 5).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
            .onAppear { text = String(value) }
            .onChange(of: value) { v in if !focused { text = String(v) } }
            .onChange(of: text) { t in if focused, let v = Int(t), range.contains(v) { value = v } }
            .onChange(of: focused) { f in if !f { text = String(value) } }
    }
}

/// Codes the game receives for each phone key.
struct KeyCodesView: View {
    @Binding var text: String

    private var codes: [Int: Int] {
        var out: [Int: Int] = [:]
        for pair in text.split(separator: ",") {
            let p = pair.split(separator: "=").compactMap { Int($0) }
            if p.count == 2 { out[p[0]] = p[1] }
        }
        return out
    }
    var body: some View {
        Form {
            ForEach(PhoneKey.all, id: \.code) { k in
                HStack {
                    Text(k.title)
                    Spacer()
                    TextField("\(k.code)", text: Binding(get: { codes[k.code].map(String.init) ?? "" }, set: { set(k.code, Int($0)) }))
                        .keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing).frame(width: 90)
                }
            }
            Button(T("Сбросить", "Reset"), role: .destructive) { text = "" }
        }.navigationTitle(T("Коды клавиш", "Key codes"))
    }
    private func set(_ key: Int, _ v: Int?) {
        var c = codes
        c[key] = v
        text = c.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
    }
}

struct TemplatesView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var names = Folders.list(Folders.templates)
    @State private var editing: Name?
    @State private var renaming: Name?
    @State private var creating = false

    struct Name: Identifiable { let id: String }

    var body: some View {
        NavigationView {
            List {
                Section(footer: Text(T("Профиль со звёздочкой получают все новые игры.", "New games get the profile marked with a star."))) {
                    ForEach(names, id: \.self) { n in
                        Button { editing = Name(id: n) } label: {
                            HStack {
                                Text(n).foregroundColor(.primary)
                                Spacer()
                                if settings.defaultTemplate == n { Image(systemName: "star.fill").foregroundColor(.accentColor) }
                            }
                        }
                        .contextMenu {
                            Button { settings.defaultTemplate = settings.defaultTemplate == n ? "" : n } label: { Label(settings.defaultTemplate == n ? T("Не для новых игр", "Not for new games") : T("Для новых игр", "Use for new games"), systemImage: "star") }
                            Button { renaming = Name(id: n) } label: { Label(T("Переименовать", "Rename"), systemImage: "pencil") }
                            Button(role: .destructive) { delete(n) } label: { Label(T("Удалить", "Delete"), systemImage: "trash") }
                        }
                        .swipeActions {
                            Button(role: .destructive) { delete(n) } label: { Label(T("Удалить", "Delete"), systemImage: "trash") }
                            Button { settings.defaultTemplate = n } label: { Label(T("Для новых", "Default"), systemImage: "star") }.tint(.accentColor)
                        }
                    }
                }
                Button { creating = true } label: { Label(T("Создать профиль", "New profile"), systemImage: "plus") }
                Button { FilePicker.open { if let u = $0.first { add(u) } } } label: { Label(T("Импорт config.json из JL-Mod", "Import config.json from JL-Mod"), systemImage: "square.and.arrow.down") }
            }
            .navigationTitle(T("Профили", "Profiles")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("Готово", "Done")) { dismiss() } } }
            .sheet(item: $editing) { ConfigView(title: $0.id, folder: .template($0.id)) }
            .sheet(isPresented: $creating) { RenameView(title: T("Название профиля", "Profile name"), name: "") { ConfigFolder.template($0.fileName).save(Profile()); refresh() } }
            .background {
                Color.clear.sheet(item: $renaming) { n in
                    RenameView(title: T("Новое название", "New name"), name: n.id) { to in
                        try? FileManager.default.moveItem(at: ConfigFolder.template(n.id).url, to: ConfigFolder.template(to.fileName).url)
                        if settings.defaultTemplate == n.id { settings.defaultTemplate = to.fileName }
                        refresh()
                    }
                }
            }
        }.navigationViewStyle(.stack)
    }
    private func refresh() { names = Folders.list(Folders.templates) }
    private func delete(_ n: String) {
        try? FileManager.default.removeItem(at: ConfigFolder.template(n).url)
        if settings.defaultTemplate == n { settings.defaultTemplate = "" }
        refresh()
    }
    private func add(_ url: URL) {
        guard let d = try? Data(contentsOf: url), let p = try? JSONDecoder().decode(Profile.self, from: d) else { return }
        var name = "JL-Mod", n = 1
        while names.contains(name) { n += 1; name = "JL-Mod \(n)" }
        ConfigFolder.template(name).save(p)
        refresh()
    }
}
