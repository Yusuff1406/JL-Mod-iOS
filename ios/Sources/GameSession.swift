import CoreHaptics
import UIKit

/// Runs one MIDlet on its own thread and passes the core's calls to the main thread.
final class GameSession {
    private(set) static var current: GameSession?
    var onScreen: ((FormScreen) -> Void)?
    var onEnd: ((String?) -> Void)?
    private var error: String?
    private var haptics: CHHapticEngine?

    func start(game: Game, midlet: Midlet, profile: Profile) {
        GameSession.current = self
        freopen(Folders.log.path, "w", stdout)
        setvbuf(stdout, nil, _IOLBF, 0)
        dup2(fileno(stdout), fileno(stderr))
        print("\(game.name) \(game.version), iOS \(UIDevice.current.systemVersion), \(profile.width)x\(profile.height)")

        jl_ios_set_respects_silent_switch(AppSettings.shared.silentSwitch ? 1 : 0)
        let bank = profile.soundBank.isEmpty ? "" : Folders.soundbanks.appendingPathComponent(profile.soundBank).path
        jl_audio_set_soundbank(bank)
        jl_audio_set_paused(0)
        var cb = JLCallbacks()
        cb.ui = { json in
            guard let json = json, let screen = FormScreen(json: Data(bytes: json, count: strlen(json))) else { return }
            DispatchQueue.main.async { GameSession.current?.show(screen) }
        }
        cb.platform_request = { url in
            guard let url = url.flatMap({ URL(string: String(cString: $0)) }) else { return }
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        }
        cb.vibrate = { ms in DispatchQueue.main.async { GameSession.current?.vibrate(Int(ms)) } }
        jl_set_callbacks(&cb)

        let jad = FileManager.default.fileExists(atPath: game.jad.path) ? game.jad.path : nil
        let props = profile.launchProperties(jad: jad)
        try? FileManager.default.createDirectory(at: game.data, withIntermediateDirectories: true)
        let resources = Bundle.main.resourcePath ?? "", data = game.data.path, jar = game.jar.path, name = midlet.className
        let t = Thread { [weak self] in
            let code = jl_run(resources, data, jar, name, props)
            print("[Session] ended with \(code)")
            DispatchQueue.main.async {
                guard let self = self else { return }
                if code < 0, self.error == nil { self.error = T("Виртуальная машина не запустилась (код \(code)).", "The virtual machine did not start (code \(code)).") }
                self.haptics?.stop()
                self.onEnd?(self.error)
                if GameSession.current === self { GameSession.current = nil }
            }
        }
        t.stackSize = 8 << 20
        t.qualityOfService = .userInteractive
        t.name = "J2ME"
        t.start()
    }

    private func show(_ s: FormScreen) {
        if s.kind == "error" { error = s.text }
        onScreen?(s)
    }

    func post(_ type: Int, _ a: Int = 0, _ b: Int = 0, _ c: Int = 0, _ text: String? = nil) {
        jl_post_event(Int32(type), Int32(truncatingIfNeeded: a), Int32(truncatingIfNeeded: b), Int32(truncatingIfNeeded: c), text)
    }

    private func vibrate(_ ms: Int) {
        guard AppSettings.shared.vibration, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        if ms <= 0 { haptics?.stop(); return }
        do {
            if haptics == nil {
                haptics = try CHHapticEngine()
                haptics?.isAutoShutdownEnabled = true
            }
            let e = CHHapticEvent(eventType: .hapticContinuous, parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 1), CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4)],
                                  relativeTime: 0, duration: min(Double(ms) / 1000, 5))
            try haptics?.start()
            try haptics?.makePlayer(with: CHHapticPattern(events: [e], parameters: [])).start(atTime: 0)
        } catch { print("[Vibra] \(error)") }
    }
}
