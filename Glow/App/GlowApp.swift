import SwiftUI

@main
struct GlowApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .frame(minWidth: 700, minHeight: 500)
                .preferredColorScheme(colorScheme)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open Folder...") {
                    openFolder()
                }
                .keyboardShortcut("o", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
                .environment(appState)
        }
    }

    private var colorScheme: ColorScheme? {
        switch appState.appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private func openFolder() {
        appState.showOpenPanel()
    }
}
