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

    init() {
        let defaults = UserDefaults.standard
        self.fontSize = defaults.object(forKey: "fontSize") as? Double ?? 15
        self.codeTheme = defaults.string(forKey: "codeTheme") ?? "xcode"
        self.appearance = defaults.string(forKey: "appearance") ?? "system"
    }

    func openFolder(_ url: URL) {
        rootFolder = url
        selectedFile = nil
    }

    func selectFile(_ url: URL) {
        selectedFile = url
    }
}
