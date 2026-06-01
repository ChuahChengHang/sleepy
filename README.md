# sleepy

A native macOS code editor, built from scratch in SwiftUI with a Liquid Glass interface. Thought of with about 3-4h of sleep.

`sleepy` is a lightweight code editor for macOS. Instead of leaning on a web view or a
prebuilt editor component, the text surface is hand-built on AppKit's `NSTextView` —
line numbers, current-line highlighting, autosave, and a custom file browser are all
written from the ground up. It's growing toward full editor intelligence (syntax
highlighting via tree-sitter, language features via LSP) and an AI assistant tab.

> **Status:** early, active development. Core editing works today. Syntax highlighting,
> language intelligence, and the AI tab are not built yet — see the [Roadmap](#roadmap--to-do).

---

## Requirements

- **macOS 26 (Tahoe) or later** — the UI uses the Liquid Glass APIs (`glassEffect`,
  `GlassEffectContainer`, `glassEffectUnion`, `.buttonStyle(.glass)`).
- **Xcode 26+** with the Swift 6 toolchain.
- A Mac (Apple Silicon or Intel).

## Build & run

1. Open `sleepy.xcodeproj` in Xcode.
2. Select the **sleepy** scheme, target **My Mac**.
3. Press **⌘R**.

On first launch, pick a workspace folder. sleepy stores a security-scoped bookmark in
`UserDefaults` and reopens that workspace automatically next time.

---

## What works today

- **Custom editor view** — `NSTextView` wrapped in `NSViewRepresentable`, monospaced,
  with undo and plain-text editing under your control (no `TextEditor` black box).
- **Open files** — click a file in the tree to load it into the editor.
- **Save & autosave** — ⌘S saves immediately; edits also autosave 2 seconds after you
  stop typing (debounced). A dirty/unsaved indicator dot shows when there are unsaved changes.
- **Line numbers** — a custom `NSRulerView` gutter that tracks lines as you scroll and edit.
- **Current-line highlighting** — a subtle bar follows the caret.
- **Workspace browser** — pick a folder, browse it as a lazy, sorted file tree
  (directories first), expand/collapse folders, select files. Workspace access persists
  across launches via security-scoped bookmarks.
- **Resizable layout** — drag to resize the folder pane vs. the editor.
- **Liquid Glass UI** — glass sidebar with animated tabs, glass panels, launch animation.

## Contributing
refer to [Contributing](CONTRIBUTING.md)

## Roadmap / To-Do

Roughly in priority order:

- [ ] **Syntax highlighting** with tree-sitter (per-language grammars + `highlights.scm`).
- [ ] **Language detection** — a registry mapping file extension / filename / shebang to a language.
- [ ] **LSP integration** — diagnostics (error underlines), completion, hover, go-to-definition,
      via language servers over JSON-RPC. (Will likely require disabling the App Sandbox.)
- [ ] **Git** - implementing git into the project to allow version control.
- [ ] **Tabs** — multiple open files at once, with per-file dirty state.
- [ ] **Editor context menu** — Save, Reveal in Finder, etc.
- [ ] **AI "Slop" tab** — the Intelligence tab is currently a placeholder.
- [ ] **Settings & profile** — the sidebar buttons exist but aren't wired up.
- [ ] **Find & replace**, and project-wide search.
- [ ] **Themes** — configurable colors and fonts.
- [ ] **Non-text files** — image/binary preview instead of failing to load.
- [ ] **Soft-wrap / horizontal-scroll toggle.**
- [ ] **Icon** - The current icon is a placeholder.

---

## Project structure

```
sleepy/
├─ sleepyApp.swift              App entry point (WindowGroup → ContentView)
├─ ContentView.swift            Root layout: Sidebar + active tab
├─ Sidebar/
│  └─ SidebarView.swift         Glass sidebar, tab switching (Files / AI)
├─ FoldersAndFiles/
│  └─ Components/
│     ├─ MainFilesView.swift    Resizable split: folder pane + editor pane
│     ├─ FolderUI/
│     │  ├─ FileStructs.swift    FileNode + FileExplorer (the file-tree model)
│     │  ├─ FolderView.swift     Workspace picker + tree, security-scoped bookmarks
│     │  └─ FileRow.swift        One row in the file tree (recursive)
│     └─ FilesUI/
│        ├─ FilesView.swift      File header (name + unsaved dot) + hosts the editor
│        ├─ CodeEditor.swift     SwiftUI wrapper: owns the document, ⌘S, dirty state
│        ├─ CodeEditorStruct.swift  EditorDocument (load / save / autosave / dirty)
│        └─ CodeEditorView.swift   NSViewRepresentable editor + gutter + line highlight
└─ IntelligenceTab/
   └─ SlopView.swift            AI assistant tab (placeholder)
```

## Architecture: how the editor is layered

The editor is intentionally split into independent layers so future features slot in cleanly:

1. **Model** — `EditorDocument` (`@Observable`) is the single source of truth for one file:
   its text, dirty state, and load/save/autosave logic.
2. **View** — `CodeEditorView` bridges AppKit's `NSTextView` into SwiftUI. `CodeTextView`
   (an `NSTextView` subclass) draws the current-line highlight; `LineNumberRulerView`
   (an `NSRulerView`) draws the gutter.
3. **Syntax** *(planned)* — tree-sitter will parse the buffer and drive highlighting by
   writing colors onto the text view's `NSTextStorage`.
4. **Intelligence** *(planned)* — an LSP client (separate process, JSON-RPC) will provide
   diagnostics, completion, and navigation.

Layers 3 and 4 are independent: highlighting (tree-sitter, in-process, instant) and
intelligence (LSP, separate process, async) complement each other rather than compete.

---

## License

sleepy is released under the [MIT License](LICENSE). You're free to use, modify, and
distribute it — **as long as you keep the copyright notice and license text**, i.e. you
credit this project and its author. See [`LICENSE`](LICENSE) for the full terms.

© 2026 Chuah Cheng Hang
