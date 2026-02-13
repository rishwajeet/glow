import SwiftUI
import MarkdownUI

struct MarkdownDetailView: View {
    let viewModel: DocumentViewModel
    @Binding var showTOC: Bool
    @Binding var scrollTarget: String?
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
                            .font(.system(size: appState.fontSize))
                            .padding(.horizontal, 48)
                            .padding(.vertical, 10)
                            .id(section.headingID ?? section.id)
                            .environment(\.openURL, OpenURLAction { url in
                                handleURL(url)
                                return .handled
                            })
                    }
                }
                .frame(maxWidth: 780)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            }
            .onChange(of: scrollTarget) { _, target in
                if let target {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(target, anchor: .top)
                    }
                    scrollTarget = nil
                    showTOC = false
                }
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
            case .encodingError:
                Text("The file is not valid UTF-8 text.")
            case .readFailed:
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
