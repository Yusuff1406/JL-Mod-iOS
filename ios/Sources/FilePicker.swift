import UIKit
import UniformTypeIdentifiers

/// The system file chooser. It always hands over copies: applications signed again by the user
/// (Feather, AltStore and so on) are often refused access to files opened in place.
final class FilePicker: NSObject, UIDocumentPickerDelegate {
    private static var current: FilePicker?
    private let done: ([URL]) -> Void
    private init(_ done: @escaping ([URL]) -> Void) { self.done = done }

    /// All kinds of files can be chosen: what iOS thinks of an extension depends on the other applications installed.
    static func open(_ types: [UTType] = [.item], multiple: Bool = false, _ done: @escaping ([URL]) -> Void) {
        guard let top = AppSettings.topController else { return }
        let p = FilePicker(done)
        current = p
        let c = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        c.allowsMultipleSelection = multiple
        c.shouldShowFileExtensions = true
        c.delegate = p
        #if targetEnvironment(simulator)
        if UserDefaults.standard.string(forKey: "demo") == "picker" { c.directoryURL = Folders.files }
        #endif
        top.present(c, animated: true)
    }

    func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        FilePicker.current = nil
        // The chooser is still going away: an alert shown right now would be lost
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.done(urls) }
    }
    func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) { FilePicker.current = nil }
}

enum FileCopy {
    /// Copies a file that may belong to another application, trying every way iOS offers.
    static func copy(_ from: URL, to: URL) throws {
        let scoped = from.startAccessingSecurityScopedResource()
        defer { if scoped { from.stopAccessingSecurityScopedResource() } }
        try? FileManager.default.removeItem(at: to)
        if (try? FileManager.default.copyItem(at: from, to: to)) != nil { return }
        var failure: NSError?, copied: Error?
        NSFileCoordinator().coordinate(readingItemAt: from, options: .withoutChanges, error: &failure) { url in
            do { try Data(contentsOf: url).write(to: to) } catch { copied = error }
        }
        if let e = failure ?? copied { throw e }
    }
}
