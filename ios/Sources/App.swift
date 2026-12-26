import SwiftUI

@main
struct JLModApp: App {
    @StateObject private var library = Library.shared
    @StateObject private var settings = AppSettings.shared
    @Environment(\.scenePhase) private var phase

    init() { jl_audio_set_volume(Float(AppSettings.shared.volume)) }

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environmentObject(library)
                .environmentObject(settings)
                .tint(Color("AccentColor"))
                .onOpenURL { library.open($0) }
                .onAppear { settings.applyTheme() }
        }
        .onChange(of: phase) { p in if p == .active, jl_is_running() == 0 { library.reload() } }
    }
}
