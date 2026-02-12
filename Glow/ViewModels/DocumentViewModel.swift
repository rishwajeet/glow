import Foundation
import Markdown

struct HeadingInfo: Identifiable, Hashable {
    let id: String
    let text: String
    let level: Int
    let sectionIndex: Int
}

struct MarkdownSection: Identifiable {
    let id: String
    let content: String
    let headingID: String?
}

struct MarkdownDocument {
    let url: URL
    let rawContent: String
    let sections: [MarkdownSection]
    let headings: [HeadingInfo]
    let wordCount: Int
    let readingTime: Int // minutes

    static let empty = MarkdownDocument(
        url: URL(fileURLWithPath: "/"),
        rawContent: "",
        sections: [],
        headings: [],
        wordCount: 0,
        readingTime: 0
    )
}

enum DocumentError: LocalizedError {
    case fileNotFound
    case permissionDenied
    case readFailed(Error)
    case encodingError
    case binaryFile

    var errorDescription: String? {
        switch self {
        case .fileNotFound: "File not found"
        case .permissionDenied: "Permission denied"
        case .readFailed(let error): "Failed to read file: \(error.localizedDescription)"
        case .encodingError: "File is not valid UTF-8 text"
        case .binaryFile: "This appears to be a binary file"
        }
    }
}

@Observable
@MainActor
final class DocumentViewModel {
    var document: MarkdownDocument = .empty
    var error: DocumentError?
    var isLoading = false

    private var fileWatcher: FileWatcher?

    func loadFile(at url: URL) {
        error = nil
        isLoading = true

        fileWatcher?.stop()
        fileWatcher = FileWatcher(target: .file(url)) { [weak self] in
            self?.reloadCurrentFile()
        }
        fileWatcher?.start()

        loadContent(from: url)
    }

    func clear() {
        fileWatcher?.stop()
        fileWatcher = nil
        document = .empty
        error = nil
        isLoading = false
    }

    private func reloadCurrentFile() {
        let url = document.url
        guard url.path != "/" else { return }
        loadContent(from: url)
    }

    private func loadContent(from url: URL) {
        isLoading = true
        error = nil

        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else {
            error = .fileNotFound
            isLoading = false
            return
        }

        guard fm.isReadableFile(atPath: url.path) else {
            error = .permissionDenied
            isLoading = false
            return
        }

        do {
            let data = try Data(contentsOf: url)

            let checkRange = data.prefix(8192)
            if checkRange.contains(0) {
                error = .binaryFile
                isLoading = false
                return
            }

            guard let content = String(data: data, encoding: .utf8) else {
                error = .encodingError
                isLoading = false
                return
            }

            let (headings, sections) = parseDocument(content)
            let words = content.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
            let readingTime = max(1, words / 200)

            document = MarkdownDocument(
                url: url,
                rawContent: content,
                sections: sections,
                headings: headings,
                wordCount: words,
                readingTime: readingTime
            )
            isLoading = false
        } catch {
            self.error = .readFailed(error)
            isLoading = false
        }
    }

    // MARK: - Unified AST-based parsing

    /// Uses swift-markdown's AST to extract headings AND determine section boundaries.
    /// This avoids the mismatch between AST heading detection and line-based splitting
    /// (e.g., headings inside code fences are correctly ignored by the AST parser).
    private func parseDocument(_ content: String) -> ([HeadingInfo], [MarkdownSection]) {
        let doc = Document(parsing: content)
        var headings: [HeadingInfo] = []
        var sections: [MarkdownSection] = []

        // Find H1/H2 heading positions using AST source ranges
        struct SplitPoint {
            let headingIndex: Int
            let line: Int // 1-based line number from AST
        }

        var splitPoints: [SplitPoint] = []
        var headingIndex = 0

        for child in doc.children {
            if let heading = child as? Heading {
                let text = heading.plainText
                let id = "heading-\(headingIndex)"
                headings.append(HeadingInfo(
                    id: id,
                    text: text,
                    level: heading.level,
                    sectionIndex: headingIndex
                ))

                // Only split on H1 and H2 for chunked rendering
                if heading.level <= 2, let range = heading.range {
                    splitPoints.append(SplitPoint(
                        headingIndex: headingIndex,
                        line: range.lowerBound.line
                    ))
                }

                headingIndex += 1
            }
        }

        // Split content into sections at H1/H2 boundaries
        let lines = content.components(separatedBy: "\n")

        if splitPoints.isEmpty {
            // No H1/H2 headings — single section
            let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                sections.append(MarkdownSection(
                    id: "section-0",
                    content: content,
                    headingID: nil
                ))
            }
        } else {
            // Build sections from split points (lines are 0-indexed, AST is 1-indexed)
            for (i, point) in splitPoints.enumerated() {
                let startLine = point.line - 1 // Convert to 0-indexed
                let endLine: Int
                if i + 1 < splitPoints.count {
                    endLine = splitPoints[i + 1].line - 1
                } else {
                    endLine = lines.count
                }

                // Content before first heading goes into its own section
                if i == 0 && startLine > 0 {
                    let preContent = lines[0..<startLine].joined(separator: "\n")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !preContent.isEmpty {
                        sections.append(MarkdownSection(
                            id: "section-pre",
                            content: preContent,
                            headingID: nil
                        ))
                    }
                }

                let sectionContent = lines[startLine..<endLine].joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !sectionContent.isEmpty {
                    sections.append(MarkdownSection(
                        id: "section-\(i)",
                        content: sectionContent,
                        headingID: headings[point.headingIndex].id
                    ))
                }
            }
        }

        return (headings, sections)
    }
}

// swift-markdown helper
private extension Heading {
    var plainText: String {
        var result = ""
        for child in children {
            if let text = child as? Text {
                result += text.string
            } else if let code = child as? InlineCode {
                result += code.code
            }
        }
        return result
    }
}
