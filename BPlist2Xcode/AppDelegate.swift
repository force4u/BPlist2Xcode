import AppKit
// Written by Claude (Anthropic)

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private static let xcodeURL = URL(fileURLWithPath: "/Applications/Xcode.app", isDirectory: true)

    private var didReceiveFiles = false
    private var pendingCount = 0

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    // MARK: - NSApplicationDelegate

    func applicationDidFinishLaunching(_ notification: Notification) {
        // ファイルなしで起動された場合は終了
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            if !didReceiveFiles { NSApp.terminate(nil) }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        didReceiveFiles = true
        pendingCount += 1
        Task { openInXcode(urls) }
    }

    // MARK: - 本体

    private func openInXcode(_ sources: [URL]) {
        var copies: [URL] = []
        var errors: [String] = []

        do {
            let folder = try makeSessionFolder()
            for source in sources {
                do {
                    copies.append(try makePlistCopy(of: source, in: folder))
                } catch {
                    errors.append("\(source.path)\n\(error.localizedDescription)")
                }
            }
        } catch {
            errors.append("作業フォルダを作成できません。\n\(error.localizedDescription)")
        }

        guard !copies.isEmpty else {
            finish(errors)
            return
        }

        guard FileManager.default.fileExists(atPath: Self.xcodeURL.path) else {
            finish(errors + ["\(Self.xcodeURL.path) が見つかりません。"])
            return
        }

        let copyErrors = errors
        NSWorkspace.shared.open(copies,
                                withApplicationAt: Self.xcodeURL,
                                configuration: NSWorkspace.OpenConfiguration()) { @Sendable _, error in
            let openError = error.map { "Xcodeで開けません。\n\($0.localizedDescription)" }
            Task { @MainActor in
                self.finish(copyErrors + [openError].compactMap { $0 })
            }
        }
    }

    /// $TMPDIR/<バンドルID>/HHmmss
    private func makeSessionFolder() throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HHmmss"

        let bundleID = Bundle.main.bundleIdentifier ?? "com.cocolog-nifty.quicktimer.bplist2xcode"
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent(formatter.string(from: Date()), isDirectory: true)

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// 中身を読んで「元の名前.plist」として書き出す（元の読み取り専用属性は引き継がない）
    private func makePlistCopy(of source: URL, in folder: URL) throws -> URL {
        var data = try Data(contentsOf: source)

        // plistとして読めるか確認。テキスト形式(.strings)だけXMLに変換
        var format = PropertyListSerialization.PropertyListFormat.xml
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: &format)
    //    if format == .openStep {
    //        data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    //    }
        
        if KeyedArchive.isArchive(plist), let resolved = KeyedArchive.resolve(plist) {
            data = try PropertyListSerialization.data(fromPropertyList: resolved, format: .xml, options: 0)
        } else if format == .openStep {
            data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        }
        
        
        // Name.plist → Name 2.plist → Name 3.plist
        let name = source.deletingPathExtension().lastPathComponent
        var destination = folder.appendingPathComponent("\(name).plist")
        var number = 2
        while FileManager.default.fileExists(atPath: destination.path) {
            destination = folder.appendingPathComponent("\(name) \(number).plist")
            number += 1
        }

        try data.write(to: destination, options: .withoutOverwriting)


try FileManager.default.setAttributes(
[.posixPermissions: 0o444],
ofItemAtPath: destination.path
)
     return destination

    }

    /// エラーがあればアラートを出し、処理がすべて終わったら終了
    private func finish(_ errors: [String]) {
        if !errors.isEmpty {
            NSApp.activate()
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "ファイルを開けませんでした"
            alert.informativeText = errors.joined(separator: "\n\n")
            alert.runModal()
        }

        pendingCount -= 1
        if pendingCount == 0 { NSApp.terminate(nil) }
    }
}
