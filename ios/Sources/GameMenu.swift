import SwiftUI

/// Emulator menu inside a game.
struct GameMenu: View {
    enum Action { case change(Profile), screenshot, edit, saveLayout, useLayout(String), type, lock, exit, close }
    let title: String
    @State var profile: Profile
    @State var orientationLocked: Bool
    let action: (Action) -> Void
    private let layouts = LayoutLibrary.names

    init(title: String, profile: Profile, orientationLocked: Bool, action: @escaping (Action) -> Void) {
        self.title = title
        _profile = State(initialValue: profile)
        _orientationLocked = State(initialValue: orientationLocked)
        self.action = action
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    HStack(spacing: 10) {
                        tile(T("Скриншот", "Screenshot"), "camera") { action(.screenshot) }
                        tile(T("Печатать", "Type text"), "keyboard") { action(.type) }
                        tile(orientationLocked ? T("Повернуть", "Unlock") : T("Без поворота", "Lock turn"), orientationLocked ? "lock.open.rotation" : "lock.rotation") { orientationLocked.toggle(); action(.lock) }
                        tile(T("Выйти", "Quit"), "rectangle.portrait.and.arrow.right", .red) { action(.exit) }
                    }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                Section(header: Text(T("Клавиатура", "Keyboard"))) {
                    Toggle(T("Показывать", "Show"), isOn: $profile.showKeyboard)
                    Picker(T("Раскладка", "Layout"), selection: $profile.keyboardType) { ForEach(KeyLayout.types, id: \.0) { Text($0.1).tag($0.0) } }
                    HStack {
                        Text(T("Непрозрачность", "Opacity"))
                        Slider(value: Binding(get: { Double(profile.keyAlpha) }, set: { profile.keyAlpha = Int($0) }), in: 0...255)
                    }
                    if profile.keyboardType != 0 { KeySizeSlider(value: $profile.keyScale) }
                    Button(T("Изменить раскладку", "Edit layout")) { action(.edit) }
                    Button(T("Сохранить раскладку…", "Save layout…")) { action(.saveLayout) }
                    if !layouts.isEmpty {
                        Menu(T("Мои раскладки", "My layouts")) { ForEach(layouts, id: \.self) { n in Button(n) { action(.useLayout(n)) } } }
                    }
                }
                Section(header: Text(T("Экран", "Screen"))) {
                    Picker(T("Фильтр", "Filter"), selection: $profile.filter) { ForEach(Profile.Filter.allCases) { Text($0.title).tag($0.rawValue) } }
                    Picker(T("Масштаб", "Scaling"), selection: $profile.scaleType) {
                        Text(T("Как есть", "Original size")).tag(0)
                        Text(T("Вписать", "Fit")).tag(1)
                        Text(T("Растянуть", "Stretch")).tag(2)
                    }
                    Picker(T("Ограничить FPS", "FPS limit"), selection: $profile.fpsLimit) {
                        Text(T("Нет", "Off")).tag(0)
                        ForEach([10, 12, 15, 20, 24, 25, 30, 40, 50, 60], id: \.self) { Text("\($0)").tag($0) }
                    }
                    Toggle(T("Показывать FPS", "Show FPS"), isOn: $profile.showFps)
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("Играть", "Play")) { action(.close) } } }
            .onChange(of: profile) { action(.change($0)) }
        }.navigationViewStyle(.stack)
    }

    private func tile(_ name: String, _ icon: String, _ color: Color = .accentColor, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            VStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 20)).foregroundColor(color).frame(height: 24)
                Text(name).font(.caption2).foregroundColor(.primary).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 4)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }.buttonStyle(.plain)
    }
}

struct KeySizeSlider: View {
    @Binding var value: Int
    var body: some View {
        VStack(alignment: .leading) {
            HStack { Text(T("Размер кнопок", "Key size")); Spacer(); Text("\(value) %").foregroundColor(.secondary).monospacedDigit() }
            Slider(value: Binding(get: { Double(value) }, set: { value = Int($0) }), in: 60...180, step: 5)
        }
    }
}
