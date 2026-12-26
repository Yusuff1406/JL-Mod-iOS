import XCTest

/// Adds a game the way a person does. The JAR is put into Documents/files by simulator.sh.
final class ImportTests: XCTestCase {
    private func shot(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/jlshots/\(name).png"))
    }
    private func first(_ list: [XCUIElement], _ wait: TimeInterval = 10) -> XCUIElement? {
        let end = Date().addingTimeInterval(wait)
        repeat {
            if let e = list.first(where: { $0.exists && $0.isHittable }) { return e }
            usleep(300_000)
        } while Date() < end
        return nil
    }

    func test1Picker() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ru)", "-demo", "picker"]
        app.launch()
        app.buttons["Добавить игру"].firstMatch.tap()
        sleep(4)
        shot("20-picker")
        let file = NSPredicate(format: "label CONTAINS 'GfxTest'")
        guard let cell = first([app.cells.matching(file).firstMatch, app.staticTexts.matching(file).firstMatch]) else {
            print("[check] no file in the picker\n" + app.debugDescription)
            return XCTFail("no file")
        }
        cell.tap()
        if let open = first([app.buttons["Open"], app.buttons["Открыть"]], 4) { open.tap() }
        sleep(3)
        shot("21-picked")
        XCTAssertTrue(app.buttons.matching(file).firstMatch.waitForExistence(timeout: 8), "the game was not added")
    }

    func test2Share() {
        let files = XCUIApplication(bundleIdentifier: "com.apple.DocumentsApp")
        files.launch()
        sleep(4)
        let file = NSPredicate(format: "label CONTAINS 'GfxTest'")
        for name in ["Browse", "On My iPhone", "JL-Mod", "files"] {
            if files.cells.matching(file).firstMatch.exists { break }
            let p = NSPredicate(format: "label BEGINSWITH %@", name)
            first([files.tabBars.buttons[name], files.cells.matching(p).firstMatch, files.buttons.matching(p).firstMatch, files.staticTexts[name]], 5)?.tap()
            sleep(2)
        }
        shot("22-files")
        guard let cell = first([files.cells.matching(file).firstMatch]) else { print("[check] files\n" + files.debugDescription); return XCTFail("no file in Files") }
        cell.press(forDuration: 1.5)
        guard let share = first([files.buttons["Share"], files.menuItems["Share"]]) else { shot("23-menu"); return XCTFail("no Share") }
        share.tap()
        sleep(4)
        shot("23-share")
        let p = NSPredicate(format: "label CONTAINS 'JL-Mod'")
        guard let target = first([files.cells.matching(p).firstMatch, files.buttons.matching(p).firstMatch, files.otherElements.matching(p).firstMatch]) else {
            print("[check] share sheet\n" + files.debugDescription)
            return XCTFail("JL-Mod is not in the share sheet")
        }
        target.tap()
        sleep(5)
        shot("24-shared")
        XCTAssertTrue(XCUIApplication().wait(for: .runningForeground, timeout: 8), "JL-Mod did not open")
    }
}
