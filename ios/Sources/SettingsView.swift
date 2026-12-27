import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var share: ShareItem?

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text(T("Вид", "Appearance"))) {
                    Picker(T("Тема", "Theme"), selection: $settings.theme) {
                        Text(T("Как в системе", "System")).tag(0)
                        Text(T("Светлая", "Light")).tag(1)
                        Text(T("Тёмная", "Dark")).tag(2)
                    }
                }
                Section(header: Text(T("В игре", "In games"))) {
                    Picker(T("Язык игр", "Game language"), selection: $settings.gameLanguage) {
                        Text(T("Как у телефона", "Same as the phone")).tag("")
                        ForEach(GameLanguage.codes, id: \.self) { Text(GameLanguage.name($0)).tag($0) }
                    }
                    Toggle(T("Не гасить экран", "Keep the screen on"), isOn: $settings.keepAwake)
                    Toggle(T("Вибрация", "Vibration"), isOn: $settings.vibration)
                    Toggle(T("Молчать в беззвучном режиме", "Obey the silent switch"), isOn: $settings.silentSwitch)
                    HStack {
                        Image(systemName: "speaker.fill").foregroundColor(.secondary)
                        Slider(value: $settings.volume, in: 0...1).accessibilityLabel(T("Громкость игр", "Game volume"))
                        Image(systemName: "speaker.wave.3.fill").foregroundColor(.secondary)
                    }
                    NavigationLink(T("Кнопки геймпада", "Controller buttons")) { PadView() }
                }
                Section(footer: Text(T("Приложи журнал, если рассказываешь о неработающей игре.", "Attach the log when you report a game that does not work."))) {
                    Button { share = ShareItem(url: Folders.log) } label: { Label(T("Журнал последней игры", "Log of the last game"), systemImage: "doc.text") }
                        .disabled(!FileManager.default.fileExists(atPath: Folders.log.path))
                }
                Section { NavigationLink(T("О программе", "About")) { AboutView() } }
            }
            .navigationTitle(T("Настройки", "Settings")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("Готово", "Done")) { dismiss() } } }
            .sheet(item: $share) { ShareSheet(items: [$0.url]) }
        }.navigationViewStyle(.stack)
    }
}

struct PadView: View {
    @EnvironmentObject var settings: AppSettings
    var body: some View {
        Form {
            ForEach(PadButton.allCases) { b in
                Picker(b.title, selection: Binding(get: { settings.pad[b.rawValue] ?? b.standard }, set: { settings.pad[b.rawValue] = $0 })) {
                    Text(T("Ничего", "Nothing")).tag(0)
                    Text(T("Меню эмулятора", "Emulator menu")).tag(PhoneKey.menu)
                    ForEach(PhoneKey.all, id: \.code) { Text($0.title).tag($0.code) }
                }
            }
            Button(T("Сбросить", "Reset"), role: .destructive) { settings.pad = [:] }
        }.navigationTitle(T("Кнопки геймпада", "Controller buttons"))
    }
}

struct AboutView: View {
    private let parts = [
        ("JL-Mod", "Yury Kharchenko, Nikita Shakarun · Apache 2.0", "https://github.com/woesss/JL-Mod"),
        ("JarBox", "Apache 2.0", "https://github.com/ccbkv/J2MEEmulator-iOS"),
        ("miniJVM", "Digital Gust · MIT, GPL 2 + Classpath Exception", "https://github.com/digitalgust/miniJVM"),
        ("M3G", "Nokia · Eclipse Public License", ""),
        ("Sonivox EAS", "Sonic Network · Apache 2.0", ""),
        ("TinySoundFont", "Bernhard Schelling · MIT", "https://github.com/schellingb/TinySoundFont"),
        ("stb_image", "Sean Barrett · MIT", "https://github.com/nothings/stb"),
    ]
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("JL-Mod для iOS").font(.title3.weight(.semibold))
                    Text(T("Версия ", "Version ") + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")).foregroundColor(.secondary)
                    Text(T("Неофициальный порт эмулятора Java-игр JL-Mod. Поддерживает 2D, Mascot Capsule и M3G.", "An unofficial port of JL-Mod, an emulator of Java phone games. Supports 2D, Mascot Capsule and M3G.")).font(.subheadline)
                }.padding(.vertical, 4)
            }
            Section(header: Text(T("Из чего сделано", "Built from"))) {
                ForEach(parts, id: \.0) { p in
                    VStack(alignment: .leading, spacing: 2) {
                        if let u = URL(string: p.2), !p.2.isEmpty { Link(p.0, destination: u) } else { Text(p.0) }
                        Text(p.1).font(.footnote).foregroundColor(.secondary)
                    }
                }
                NavigationLink(T("Тексты лицензий", "Licence texts")) {
                    ScrollView { Text(licences).font(.system(.caption2, design: .monospaced)).textSelection(.enabled).padding() }
                }
            }
        }.navigationTitle(T("О программе", "About"))
    }
    private var licences: String {
        Bundle.main.url(forResource: "Licences", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }
}
