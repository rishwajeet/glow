import SwiftUI
import MarkdownUI

struct MarkdownDetailView: View {
    let viewModel: DocumentViewModel
    @Binding var showTOC: Bool
    @State private var scrollProxy: ScrollViewProxy?
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            if let error = viewModel.error {
                errorView(error)
            } else if viewModel.isLoading {
                ProgressView("Loading...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                markdownContent
            }
        }
    }

    private var markdownContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(viewModel.document.sections) { section in
                        Markdown(section.content)
                            .markdownTheme(.gitHub)
                            .textSelection(.enabled)
                            .padding(.horizontal, 40)
                            .padding(.vertical, 8)
                            .id(section.headingID ?? section.id)
                            .environment(\.openURL, OpenURLAction { url in
                                handleURL(url)
                                return .handled
                            })
                    }
                }
                .padding(.vertical, 20)
            }
            .onAppear { scrollProxy = proxy }
        }
        .onReceive(NotificationCenter.default.publisher(for: .scrollToHeading)) { notification in
            if let headingID = notification.object as? String {
                withAnimation {
                    scrollProxy?.scrollTo(headingID, anchor: .top)
                }
                showTOC = false
            }
        }
    }

    private func errorView(_ error: DocumentError) -> some View {
        ContentUnavailableView {
            Label(error.errorDescription ?? "Error", systemImage: "exclamationmark.triangle")
        } description: {
            switch error {
            case .fileNotFound:
                Text("The file may have been moved or deleted.")
            case .permissionDenied:
                Text("You don't have permission to read this file.")
            case .binaryFile:
                Text("Glow can only display text-based Markdown files.")
            default:
                Text("Try opening the file again.")
            }
        }
    }

    private func handleURL(_ url: URL) {
        let scheme = url.scheme?.lowercased() ?? ""
        guard scheme == "https" || scheme == "http" else {
            return
        }
        openURL(url)
    }
}

// MARK: - Notification for TOC scroll

extension Notification.Name {
    static let scrollToHeading = Notification.Name("scrollToHeading")
}
