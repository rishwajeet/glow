import SwiftUI

struct FileTreeView: View {
    @Environment(AppState.self) private var appState
    let viewModel: DocumentViewModel
    @State private var fileNodes: [FileNode] = []
    @State private var directoryWatcher: FileWatcher?

    var body: some View {
        List(selection: Binding(
            get: { appState.selectedFile },
            set: { url in
                if let url, !url.hasDirectoryPath {
                    appState.selectFile(url)
                }
            }
        )) {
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
        .listStyle(.sidebar)
        .onChange(of: appState.rootFolder) { _, newFolder in
            setupDirectory(newFolder)
        }
        .task {
            if let folder = appState.rootFolder {
                setupDirectory(folder)
            }
        }
    }

    private func setupDirectory(_ folder: URL?) {
        directoryWatcher?.stop()
        guard let folder else {
            fileNodes = []
            return
        }

        fileNodes = FileNode.buildTree(at: folder)

        directoryWatcher = FileWatcher(target: .directory(folder)) { [folder] in
            // Full tree rebuild on any directory change
            fileNodes = FileNode.buildTree(at: folder)
        }
        directoryWatcher?.start()
    }
}
