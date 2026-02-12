import Foundation

struct FileNode: Identifiable, Hashable {
    let id: URL
    let name: String
    let url: URL
    let isDirectory: Bool
    let children: [FileNode]?

    static func buildTree(at root: URL) -> [FileNode] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var nodes: [FileNode] = []
        for url in contents.sorted(by: { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }) {
            // Resolve symlinks and verify path stays within root
            let resolved = url.resolvingSymlinksInPath()
            let rootResolved = root.resolvingSymlinksInPath()
            guard resolved.path.hasPrefix(rootResolved.path) else { continue }

            let resourceValues = try? url.resourceValues(forKeys: [.isDirectoryKey])
            let isDir = resourceValues?.isDirectory ?? false

            if isDir {
                let childNodes = buildTree(at: url)
                // Only include directories that contain .md files (directly or nested)
                if !childNodes.isEmpty {
                    nodes.append(FileNode(
                        id: url,
                        name: url.lastPathComponent,
                        url: url,
                        isDirectory: true,
                        children: childNodes
                    ))
                }
            } else if isMarkdownFile(url) {
                nodes.append(FileNode(
                    id: url,
                    name: url.lastPathComponent,
                    url: url,
                    isDirectory: false,
                    children: nil
                ))
            }
        }
        return nodes
    }

    private static func isMarkdownFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ["md", "markdown", "mdown", "mkd"].contains(ext)
    }
}
