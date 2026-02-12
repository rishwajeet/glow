import Foundation

@MainActor
final class FileWatcher {
    enum WatchTarget {
        case file(URL)
        case directory(URL)
    }

    private var source: DispatchSourceFileSystemObject?
    private var fileDescriptor: Int32 = -1
    private let target: WatchTarget
    private let onChange: @MainActor () -> Void
    private var debounceTask: Task<Void, Never>?

    init(target: WatchTarget, onChange: @escaping @MainActor () -> Void) {
        self.target = target
        self.onChange = onChange
    }

    func start() {
        stop()
        let path: String
        switch target {
        case .file(let url):
            path = url.path
        case .directory(let url):
            path = url.path
        }

        fileDescriptor = open(path, O_EVTONLY)
        guard fileDescriptor >= 0 else { return }

        let eventMask: DispatchSource.FileSystemEvent = switch target {
        case .file: [.write, .delete, .rename, .extend]
        case .directory: [.write, .delete, .rename]
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileDescriptor,
            eventMask: eventMask,
            queue: .main
        )

        source.setEventHandler { [weak self] in
            guard let self else { return }
            let events = source.data

            // Handle file deletion/rename — editor write-then-rename pattern
            if events.contains(.delete) || events.contains(.rename) {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    // Brief delay for the editor to finish its rename
                    try? await Task.sleep(for: .milliseconds(100))
                    self.start() // Re-attach watcher
                    self.fireDebounced()
                }
                return
            }

            Task { @MainActor [weak self] in
                self?.fireDebounced()
            }
        }

        source.setCancelHandler { [fd = fileDescriptor] in
            if fd >= 0 {
                close(fd)
            }
        }

        source.resume()
        self.source = source
    }

    func stop() {
        debounceTask?.cancel()
        debounceTask = nil
        source?.cancel()
        source = nil
        fileDescriptor = -1
    }

    private func fireDebounced() {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.onChange()
        }
    }

    deinit {
        source?.cancel()
        // File descriptor closed by cancel handler
    }
}
