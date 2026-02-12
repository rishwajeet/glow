import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = DocumentViewModel()
    @State private var showTOC = false
    @State private var scrollTarget: String?
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            if appState.rootFolder != nil {
                FileTreeView(viewModel: viewModel)
            } else {
                ContentUnavailableView(
                    "No Folder Open",
                    systemImage: "folder",
                    description: Text("Open a folder with \u{2318}O to browse Markdown files")
                )
            }
        } detail: {
            if viewModel.error != nil || !viewModel.document.rawContent.isEmpty {
                MarkdownDetailView(
                    viewModel: viewModel,
                    showTOC: $showTOC,
                    scrollTarget: $scrollTarget
                )
            } else {
                ContentUnavailableView(
                    "Select a File",
                    systemImage: "doc.text",
                    description: Text("Choose a Markdown file from the sidebar")
                )
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if !viewModel.document.headings.isEmpty {
                    Button {
                        showTOC.toggle()
                    } label: {
                        Label("Table of Contents", systemImage: "list.bullet")
                    }
                    .keyboardShortcut("t", modifiers: .command)
                    .popover(isPresented: $showTOC) {
                        TOCPopoverView(
                            headings: viewModel.document.headings,
                            scrollTarget: $scrollTarget
                        )
                        .frame(width: 280, height: 400)
                    }
                }

                if viewModel.document.wordCount > 0 {
                    Text("\(viewModel.document.wordCount) words · \(viewModel.document.readingTime) min")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(viewModel.document.url.path == "/" ? "Glow" : viewModel.document.url.lastPathComponent)
        .navigationSubtitle(appState.rootFolder?.lastPathComponent ?? "")
        .onChange(of: appState.selectedFile) { _, newFile in
            if let url = newFile {
                viewModel.loadFile(at: url)
            } else {
                viewModel.clear()
            }
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }

            let resolved = url.resolvingSymlinksInPath()
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: resolved.path, isDirectory: &isDir),
                  isDir.boolValue else { return }

            Task { @MainActor in
                appState.openFolder(resolved)
            }
        }
        return true
    }
}
