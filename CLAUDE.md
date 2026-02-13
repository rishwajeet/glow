# Glow - Native macOS Markdown Viewer

## Quick Start

```bash
cd /Users/rishwajeetsingh/Documents/machine_house/glow
xcodegen generate
open Glow.xcodeproj
# Build & Run on macOS 26+
```

Requires: Xcode 26.2 with macOS 26.0 SDK, xcodegen (`brew install xcodegen`).

### CLI Build
```bash
xcodebuild build -project Glow.xcodeproj -scheme Glow -destination "platform=macOS"
```

### Direct Distribution (unsigned)
1. Product > Archive in Xcode
2. Distribute App > Custom > Copy App
3. Requires Hardened Runtime (already enabled in project.yml)

## Architecture

```
SwiftUI Views -> @Observable ViewModels -> Services -> Models
```

MVVM with `@Observable` + `@MainActor` (macOS 26+, Swift 6). Single-window app with NavigationSplitView.

## Project Structure

```
glow/
├── project.yml                    # XcodeGen spec — source of truth
├── README.md                      # Public-facing docs
├── LICENSE                        # MIT
├── CHANGELOG.md                   # Release history
├── Glow/
│   ├── App/
│   │   ├── GlowApp.swift              # @main, WindowGroup, commands
│   │   └── ContentView.swift           # NavigationSplitView layout
│   ├── Models/
│   │   ├── AppState.swift              # @Observable navigation + prefs + recents
│   │   └── FileNode.swift              # Recursive file tree model + flatten helper
│   ├── ViewModels/
│   │   └── DocumentViewModel.swift     # File loading, heading extraction, chunked sections
│   ├── Services/
│   │   └── FileWatcher.swift           # Unified DispatchSource file + directory watcher
│   ├── Views/
│   │   ├── FileTreeView.swift          # Sidebar: search, flat/tree toggle, recents
│   │   ├── MarkdownDetailView.swift    # Chunked markdown renderer
│   │   ├── TOCPopoverView.swift        # Table of contents popover
│   │   └── SettingsView.swift          # User preferences
│   └── Resources/
│       └── Assets.xcassets
├── GlowTests/
└── GlowUITests/
```

## Key Technical Decisions

- **MarkdownUI 2.4.1** for rendering — stable, with chunked LazyVStack for large files
- **swift-markdown** (Apple) for AST parsing and heading extraction
- **HighlightSwift** for syntax highlighting with NSCache (20MB limit)
- **DispatchSource** for file watching with 300ms debounce
- **No network entitlement** — fully offline, blocks remote image tracking
- **URL scheme allowlist** — only https/http links allowed
- **Hardened Runtime** — enabled for direct distribution compatibility

## Sidebar Features

- **Tree view** (default): OutlineGroup with folder hierarchy
- **Flat view**: Toggle button, shows all .md files with relative paths
- **Search**: `.searchable()` filters files by name across all subdirectories
- **Recents**: Last 5 opened files, persisted via URL bookmark data in UserDefaults

## Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| swift-markdown | >= 0.4.0 | Parse .md to AST |
| MarkdownUI | 2.4.1 | Render markdown blocks |
| HighlightSwift | >= 1.1.0 | Code syntax highlighting |
| NetworkImage | >= 6.0.0 | Image loading |

## Build Notes

- **Deployment target**: macOS 26.0
- **Swift version**: 6.0 (strict concurrency)
- **Hardened Runtime**: enabled
- `project.yml` is the source of truth. Run `xcodegen generate` after editing.
- App Sandbox: enabled with files.user-selected.read-only only
- Bundle ID: `com.glow.app`
