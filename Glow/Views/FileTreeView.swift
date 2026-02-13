import SwiftUI

struct FileTreeView: View {
    @Environment(AppState.self) private var appState
    let viewModel: DocumentViewModel
    @State private var fileNodes: [FileNode] = []
    @State private var directoryWatcher: FileWatcher?
    @State private var searchText = ""
    @State private var isFlat = false

    private var isSearching: Bool { !searchText.isEmpty }

    private var flatFiles: [FileNode] {
        FileNode.flattenFiles(fileNodes)
    }

    private var searchResults: [FileNode] {
        let query = searchText.lowercased()
        return flatFiles.filter { $0.name.lowercased().contains(query) }
    }

    var body: some View {
        List(selection: Binding(
            get: { appState.selectedFile },
            set: { url in
                if let url, !url.hasDirectoryPath {
                    appState.selectFile(url)
                }
            }
        )) {
            // Recents section — shown when not searching and recents exist
            if !isSearching {
                let recents = appState.filteredRecents
                if !recents.isEmpty {
                    Section("Recents") {
                        ForEach(recents, id: \.self) { url in
                            recentRow(url)
                                .tag(url)
                        }
                    }
                }
            }

            // Main content
            if isSearching {
                ForEach(searchResults) { node in
                    flatFileRow(node)
                        .tag(node.url)
                }
            } else if isFlat {
                ForEach(flatFiles) { node in
                    flatFileRow(node)
                        .tag(node.url)
                }
            } else {
                OutlineGroup(fileNodes, id: \.id, children: \.children) { node in
                    Label {
                        Text(node.name)
                            .lineLimit(1)
                    } icon: {
                        Image(systemName: node.isDirectory ? "folder.fill" : "doc.text.fill")
                            .foregroundStyle(node.isDirectory ? Color.secondary : Color.accentColor)
                    }
                    .tag(node.url)
                }
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $searchText, prompt: "Search files")
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    isFlat.toggle()
                } label: {
                    Image(systemName: isFlat ? "list.bullet" : "filemenu.and.selection")
                }
                .help(isFlat ? "Tree view" : "Flat list")
                .disabled(isSearching)
            }
        }
        .onChange(of: appState.rootFolder) { _, newFolder in
            setupDirectory(newFolder)
        }
        .task {
            if let folder = appState.rootFolder {
                setupDirectory(folder)
            }
        }
    }

    // MARK: - Row Views

    private func flatFileRow(_ node: FileNode) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(node.name)
                    .lineLimit(1)
                Text(relativePath(for: node.url))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } icon: {
            Image(systemName: "doc.text.fill")
                .foregroundStyle(Color.accentColor)
        }
    }

    private func recentRow(_ url: URL) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(url.lastPathComponent)
                    .lineLimit(1)
                Text(url.deletingLastPathComponent().lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } icon: {
            Image(systemName: "clock.fill")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Helpers

    private func relativePath(for url: URL) -> String {
        guard let root = appState.rootFolder else { return url.lastPathComponent }
        let rootPath = root.path(percentEncoded: false)
        let filePath = url.deletingLastPathComponent().path(percentEncoded: false)
        if filePath.hasPrefix(rootPath) {
            let relative = String(filePath.dropFirst(rootPath.count))
            let trimmed = relative.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return trimmed.isEmpty ? "/" : trimmed
        }
        return url.lastPathComponent
    }

    private func setupDirectory(_ folder: URL?) {
        directoryWatcher?.stop()
        guard let folder else {
            fileNodes = []
            return
        }

        fileNodes = FileNode.buildTree(at: folder)

        directoryWatcher = FileWatcher(target: .directory(folder)) { [folder] in
            fileNodes = FileNode.buildTree(at: folder)
        }
        directoryWatcher?.start()
    }
}
