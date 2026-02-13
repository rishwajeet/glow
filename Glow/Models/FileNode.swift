import Foundation

struct FileNode: Identifiable, Hashable {
    var id: URL { url }
    var name: String { url.lastPathComponent }
    let url: URL
    let isDirectory: Bool
    let children: [FileNode]?

    static func buildTree(at root: URL) -> [FileNode] {
        let fm = FileManager.default
        let rootResolved = root.resolvingSymlinksInPath()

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
            guard resolved.path.hasPrefix(rootResolved.path) else { continue }

            let resourceValues = try? url.resourceValues(forKeys: [.isDirectoryKey])
            let isDir = resourceValues?.isDirectory ?? false

            if isDir {
                let childNodes = buildTree(at: url)
                if !childNodes.isEmpty {
                    nodes.append(FileNode(
                        url: url,
                        isDirectory: true,
                        children: childNodes
                    ))
                }
            } else if isMarkdownFile(url) {
                nodes.append(FileNode(
                    url: url,
                    isDirectory: false,
                    children: nil
                ))
            }
        }
        return nodes
    }

    static func flattenFiles(_ nodes: [FileNode]) -> [FileNode] {
        var result: [FileNode] = []
        for node in nodes {
            if node.isDirectory, let children = node.children {
                result.append(contentsOf: flattenFiles(children))
            } else {
                result.append(node)
            }
        }
        return result
    }

    private static func isMarkdownFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ["md", "markdown", "mdown", "mkd"].contains(ext)
    }
}
