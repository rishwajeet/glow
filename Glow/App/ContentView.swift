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
                sidebarEmptyState
            }
        } detail: {
            if viewModel.error != nil || !viewModel.document.rawContent.isEmpty {
                MarkdownDetailView(
                    viewModel: viewModel,
                    showTOC: $showTOC,
                    scrollTarget: $scrollTarget
                )
            } else {
                detailEmptyState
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

    // MARK: - Empty States

    private var sidebarEmptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "folder.badge.plus")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text("No Folder Open")
                .font(.headline)
                .foregroundStyle(.secondary)
            Button("Open Folder...") {
                appState.showOpenPanel()
            }
            .controlSize(.large)
            Text("or drag a folder here")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var detailEmptyState: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "doc.richtext")
                .font(.system(size: 56, weight: .thin))
                .foregroundStyle(.quaternary)
            if appState.rootFolder != nil {
                Text("Select a Markdown file")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Text("Choose a file from the sidebar to preview it")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            } else {
                Text("Open a folder to get started")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Button("Open Folder...") {
                    appState.showOpenPanel()
                }
                .controlSize(.large)
                .padding(.top, 4)
                Text("or drop a folder anywhere")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Drop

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
