import SwiftUI

@Observable
@MainActor
final class AppState {
    var rootFolder: URL?
    var selectedFile: URL?

    var fontSize: Double {
        didSet { UserDefaults.standard.set(fontSize, forKey: "fontSize") }
    }
    var codeTheme: String {
        didSet { UserDefaults.standard.set(codeTheme, forKey: "codeTheme") }
    }
    var appearance: String {
        didSet { UserDefaults.standard.set(appearance, forKey: "appearance") }
    }
    var recentFiles: [URL] {
        didSet {
            let bookmarks = recentFiles.compactMap { try? $0.bookmarkData() }
            UserDefaults.standard.set(bookmarks, forKey: "recentFiles")
        }
    }

    init() {
        let defaults = UserDefaults.standard
        self.fontSize = defaults.object(forKey: "fontSize") as? Double ?? 15
        self.codeTheme = defaults.string(forKey: "codeTheme") ?? "xcode"
        self.appearance = defaults.string(forKey: "appearance") ?? "system"

        if let bookmarks = defaults.array(forKey: "recentFiles") as? [Data] {
            self.recentFiles = bookmarks.compactMap { data in
                var stale = false
                return try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale)
            }
        } else {
            self.recentFiles = []
        }
    }

    func openFolder(_ url: URL) {
        rootFolder = url
        selectedFile = nil
    }

    func selectFile(_ url: URL) {
        selectedFile = url
        trackRecent(url)
    }

    func trackRecent(_ url: URL) {
        recentFiles.removeAll { $0 == url }
        recentFiles.insert(url, at: 0)
        if recentFiles.count > 5 {
            recentFiles = Array(recentFiles.prefix(5))
        }
    }

    /// Recents filtered to files under current root that still exist on disk.
    var filteredRecents: [URL] {
        guard let root = rootFolder else { return [] }
        let rootPath = root.resolvingSymlinksInPath().path
        let fm = FileManager.default
        return recentFiles.filter { url in
            url.resolvingSymlinksInPath().path.hasPrefix(rootPath) && fm.fileExists(atPath: url.path)
        }
    }

    func showOpenPanel() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder containing Markdown files"
        panel.prompt = "Open"

        if panel.runModal() == .OK, let url = panel.url {
            openFolder(url)
        }
    }
}
