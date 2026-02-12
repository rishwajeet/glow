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

        // Set up file watcher for live reload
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

            // Check for binary file (null bytes in first 8KB)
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

            let headings = extractHeadings(from: content)
            let sections = splitIntoSections(content: content, headings: headings)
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

    // MARK: - Heading Extraction (inline MarkupWalker)

    private func extractHeadings(from content: String) -> [HeadingInfo] {
        let doc = Document(parsing: content)
        var headings: [HeadingInfo] = []
        var index = 0

        for child in doc.children {
            if let heading = child as? Heading {
                let text = heading.plainText
                let id = "heading-\(index)"
                headings.append(HeadingInfo(
                    id: id,
                    text: text,
                    level: heading.level,
                    sectionIndex: index
                ))
                index += 1
            }
        }
        return headings
    }

    // MARK: - Chunked Section Splitting

    private func splitIntoSections(content: String, headings: [HeadingInfo]) -> [MarkdownSection] {
        let lines = content.components(separatedBy: "\n")
        var sections: [MarkdownSection] = []
        var currentLines: [String] = []
        var currentHeadingID: String? = nil
        var sectionIndex = 0
        var headingIndex = 0

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isH1orH2 = trimmed.hasPrefix("# ") || trimmed.hasPrefix("## ")

            if isH1orH2 && !currentLines.isEmpty {
                // Flush previous section
                let content = currentLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !content.isEmpty {
                    sections.append(MarkdownSection(
                        id: "section-\(sectionIndex)",
                        content: content,
                        headingID: currentHeadingID
                    ))
                    sectionIndex += 1
                }
                currentLines = []
                currentHeadingID = headingIndex < headings.count ? headings[headingIndex].id : nil
                headingIndex += 1
            } else if isH1orH2 && currentLines.isEmpty {
                currentHeadingID = headingIndex < headings.count ? headings[headingIndex].id : nil
                headingIndex += 1
            }

            currentLines.append(line)
        }

        // Flush remaining
        let remaining = currentLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !remaining.isEmpty {
            sections.append(MarkdownSection(
                id: "section-\(sectionIndex)",
                content: remaining,
                headingID: currentHeadingID
            ))
        }

        // If no sections were created (no H1/H2), treat entire content as one section
        if sections.isEmpty && !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            sections.append(MarkdownSection(
                id: "section-0",
                content: content,
                headingID: nil
            ))
        }

        return sections
    }
}

// Markdown (swift-markdown) helper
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
