import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        Form {
            Section("Appearance") {
                Picker("Appearance", selection: $state.appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }

                HStack {
                    Text("Font Size")
                    Slider(value: $state.fontSize, in: 11...24, step: 1)
                    Text("\(Int(appState.fontSize)) pt")
                        .monospacedDigit()
                        .frame(width: 44)
                }
            }

            Section("Code Blocks") {
                Picker("Theme", selection: $state.codeTheme) {
                    Text("Xcode").tag("xcode")
                    Text("GitHub").tag("github")
                    Text("Atom One Dark").tag("atom-one-dark")
                    Text("Solarized").tag("solarized-light")
                    Text("Monokai").tag("monokai")
                }
            }

            Section("About") {
                LabeledContent("Version", value: "1.0.0")
                LabeledContent("Build", value: "1")
                Text("A beautiful native Markdown viewer for macOS.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 320)
    }
}
