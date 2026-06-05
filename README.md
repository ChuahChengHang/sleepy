# sleepy

A native macOS code editor, built from scratch in SwiftUI with a Liquid Glass interface.
Thought of on about 3–4h of sleep.

`sleepy` is a lightweight code editor for macOS. Instead of leaning on a web view or a prebuilt
editor component, the text surface is hand-built on AppKit's `NSTextView` — line numbers,
current-line highlighting, autosave, and a custom file browser are all written from the ground up.
On top of that it has editor **tabs**, **tree-sitter syntax highlighting for 14 languages**,
**themes**, a **language-server (LSP) intelligence** layer, **project-wide search**, a VS Code-style
**bottom panel** (Problems + integrated terminal), an in-app **Build / Run / Stop** pipeline (Xcode
projects, Swift packages, or a single file), a built-in **Git source-control** tab, multi-ecosystem
**package management**, and a **multi-provider AI assistant** (Anthropic, OpenAI, Google).

> **Status:** active development, and a genuinely usable editor. Editing, tabs, highlighting,
> themes/settings, search, source control, LSP diagnostics + go-to-definition, build/run, and the AI
> tab all work today — see [What works](#what-works-today). Rough edges remain (large-file
> performance, LSP completion/hover, more language servers) — see the [Roadmap](#roadmap--to-do).

---

## Requirements

- **macOS 26 (Tahoe) or later** — the UI uses the Liquid Glass APIs (`glassEffect`,
  `GlassEffectContainer`, `glassEffectUnion`, `.buttonStyle(.glass)`).
- **Xcode 26+** with the Swift 6 toolchain.
- A Mac (Apple Silicon or Intel).

**Dependencies** (resolved automatically via Swift Package Manager):

- [`SwiftTreeSitter`](https://github.com/ChimeHQ/SwiftTreeSitter) plus the tree-sitter grammars for
  Swift, JSON, Python, JavaScript, TypeScript, Rust, Go, C, C++, Ruby, HTML, CSS, Bash, and Java —
  the syntax-highlighting engine.
- [`SwiftTerm`](https://github.com/migueldeicaza/SwiftTerm) for the integrated terminal emulator.
- **sourcekit-lsp** for Swift language intelligence — it ships with Xcode (`xcrun sourcekit-lsp`),
  so there's nothing extra to install.
- The AI tab needs an **API key** for whichever provider you pick (Anthropic, OpenAI, or Google),
  entered in Settings and stored in the keychain (device-only, never synced).

## Build & run

1. Open `sleepyClaude.xcodeproj` in Xcode.
2. Select the **sleepyClaude** scheme, target **My Mac**.
3. Press **⌘R**.

> **Note:** the Source Control tab shells out to your system `git`, the LSP layer spawns
> `sourcekit-lsp`, the terminal spawns your login shell, and Build/Run drives `xcodebuild` /
> `swift build` / `simctl` — all external processes the App Sandbox blocks. The sandbox is therefore
> disabled (`ENABLE_APP_SANDBOX = NO`). Re-enable it in the target's build settings if you don't need
> Git, language intelligence, the terminal, or build/run.

On first launch, pick a workspace folder. sleepy stores a security-scoped bookmark in `UserDefaults`
and reopens that workspace automatically next time.

---

## What works today

### Editing

- **Custom editor view** — `NSTextView` wrapped in `NSViewRepresentable`, monospaced, with undo and
  plain-text editing under your control (no `TextEditor` black box).
- **Open files** — click a file in the tree to load it into the editor.
- **Save & autosave** — ⌘S saves immediately; edits also autosave 2 seconds after you stop typing
  (debounced). A dirty/unsaved indicator dot shows when there are unsaved changes.
- **Line numbers** — a custom `NSRulerView` gutter that tracks lines as you scroll and edit.
- **Current-line highlighting** — a subtle bar follows the caret.
- **Editor tabs** — open many files at once; each tab tracks its own dirty state, with an animated
  glass tab bar.
- **Find & replace** — the native `NSTextView` find bar (⌘F). **Soft-wrap toggle.**
- **Image & binary preview** — non-text files get a fitting preview instead of failing to load.

### Workspace & files

- **Workspace browser** — pick a folder, browse it as a lazy, sorted file tree (directories first),
  expand/collapse folders, select files. Access persists across launches via security-scoped
  bookmarks.
- **Per-file language icons** — each file shows a brand-coloured language badge (the Swift bird,
  JS/TS wordmarks, Python, JSON, Markdown, Shell, …) instead of a generic doc, in the tree, the
  tabs, and the editor header; images/binaries get a fitting symbol.
- **File-tree actions** — the selected row is highlighted (with hover feedback); **double-click a
  name to rename inline**; right-click to create / rename / delete (to Trash) / reveal in Finder /
  copy path.
- **Resizable layout** — drag to resize the folder pane vs. the editor.
- **Project-wide search** — a Search tab scans the workspace off the main actor; clicking a result
  (or a Problems-panel diagnostic) opens the file and scrolls to, selects, and flashes the exact line.

### Syntax & language intelligence

- **Tree-sitter syntax highlighting** — real grammars + embedded `highlights` queries for **Swift,
  JSON, Python, JavaScript, TypeScript, Rust, Go, C, C++, Ruby, HTML, CSS, Shell (Bash), and Java**.
  Languages without a wired grammar (and any parse failure) fall through to a from-scratch
  `ScannerHighlighter`, so the editor is always coloured. All behind one `SyntaxHighlighting`
  protocol, driven by the active `Theme`.
- **Language detection** — maps file extension / filename / shebang to a language.
- **Language intelligence (LSP)** — a JSON-RPC client drives `sourcekit-lsp` for Swift. Diagnostics
  show as **inline underlines on the line** and in a **Problems** panel; **⌘-click jumps to a
  symbol's definition** (opening the target file at its line).
- **Themes & settings** — pick a theme (Midnight / Solar / Mono), font, size, tab width, and
  soft-wrap default. Persisted to `UserDefaults`.

### Build, run & terminal

- **Bottom panel** — a VS Code-style drawer under the editor with **Problems** and **Terminal** tabs:
  drag to resize, maximize, and (for the terminal) split. It only ever covers the code editor, never
  the folder pane or sidebar.
- **Integrated terminal** — real PTY shells (SwiftTerm) with **tabs** and **split**, rooted at the
  workspace folder. Open it from the sidebar, with **⌘`**, or the editor header.
- **Build / Run / Stop** — Xcode-style: **Build (⌘B)** compiles, **Run (⌘R)** launches, **Stop (⌘.)**
  cancels. The pipeline is platform-aware:
  - **Xcode project / workspace** → builds with `xcodebuild`, shows an in-app status pill, and routes
    compile errors into the Problems panel. macOS apps launch on the Mac; iOS apps boot the
    simulator and install + launch via `simctl` (with a one-tap prompt to download a runtime if none
    is installed).
  - **Swift package** → `swift build --product …`, then runs the built executable. Compile errors
    feed the Problems panel.
  - **Otherwise** → runs the active file by language (`python3`, `node`, `tsx`, `sh`, …) in a separate
    **Run** terminal tab, kept out of your interactive shell.
- **Package management** — File ▸ **Add Package Dependency…** detects the workspace's ecosystem from
  its manifest + lockfiles (Swift Package, npm / Yarn / pnpm / Bun, Cargo, Go modules, pip) and runs
  the matching add command in the terminal.

### Source control & AI

- **Source control (Git)** — an Xcode-style tab: current branch (with **↑ahead / ↓behind** counts vs.
  the upstream) and a **branch switch / create** menu, staged vs. unstaged changes, stage/unstage, an
  **All Changes** workspace-wide review that opens by default, and an Xcode-like **side-by-side
  comparison** (before | after, line numbers, change tinting) with an **Inline** toggle.
  **Clickable commit history** (select a commit to see its full patch), **amend**, **stash / pop**,
  **fetch / pull / push** (run off-main so a stalled remote can't freeze the UI), **discard with
  confirmation**, and commit. Initializes a repo if there isn't one.
- **AI assistant** — a streaming chat that talks to **Anthropic, OpenAI, or Google** (pick the model
  in Settings; each provider's key is stored separately in the keychain). The active project + open
  files can optionally be shared as context, and **one-tap skills** (Explain, Review, Add Docs, Write
  Tests, Refactor) run a canned prompt against the focused file.

### UI

- **Menu bar & keyboard shortcuts** — File (Open Folder ⌘O, Add Package Dependency…, Save ⌘S, Close
  Tab ⌘W); a **View** menu to switch panels (Files ⌘1, Source Control ⌘2, Search ⌘3, Assistant ⌘4),
  toggle the terminal (⌘`), show Problems (⇧⌘M), clear (⌘K) and split (⇧⌘D) the terminal; a **Run**
  menu (Build ⌘B, Run ⌘R, Stop ⌘.); Find in Files (⇧⌘F); plus the standard Edit menu.
- **Liquid Glass UI** — glass sidebar with animated tabs, glass panels, a launch animation, and
  animated transitions throughout.

## Contributing

Refer to [Contributing](CONTRIBUTING.md), and [`CODING_STYLE.md`](CODING_STYLE.md) for the house style.

## Roadmap / To-Do

Done:

- [x] **Tree-sitter highlighting** — 14 grammars, with a scanner fallback, behind a protocol.
- [x] **Language detection** — extension / filename / shebang registry.
- [x] **LSP integration** — JSON-RPC client + `sourcekit-lsp` for Swift; inline diagnostics + Problems panel.
- [x] **Go to definition** — ⌘-click a symbol to jump to its definition (request/response LSP client).
- [x] **Tabs** — multiple open files with per-file dirty state.
- [x] **Editor & file-tree context menus** — save, reveal, copy path, new / rename / delete.
- [x] **Source control (Git)** — stage/diff/commit/init, branches, ahead/behind, clickable history,
      amend, stash/pop, fetch/pull/push, discard, side-by-side & inline diffs.
- [x] **Bottom panel** — Problems + integrated terminal, resizable/maximizable, split terminal.
- [x] **Build / Run / Stop** — in-app pipeline for Xcode projects, Swift packages, and single files.
- [x] **iOS Simulator** — scheme/device picker + build, boot, install & launch on the simulator.
- [x] **Package management** — detect SwiftPM / npm / Yarn / pnpm / Bun / Cargo / Go / pip and add deps.
- [x] **Multi-provider AI** — streaming chat across Anthropic / OpenAI / Google, with one-tap skills.
- [x] **Settings & profile** — wired up, persisted; keychain-backed per-provider API keys.
- [x] **Find & replace**, and **project-wide search**.
- [x] **Jump to line** — clicking a search result or a Problems diagnostic opens + flashes the line.
- [x] **Themes** — configurable colors and fonts. **Non-text files** — image / binary preview. **Soft-wrap toggle.**

Still to do:

- [ ] **LSP completion & hover** — the request/response client is in (go-to-definition works); these are next.
- [ ] **More language servers** — only Swift (sourcekit-lsp) is wired today.
- [ ] **Tree-sitter for the remaining languages** — Objective-C / PHP / Lua / YAML / TOML / Markdown still use the scanner.
- [ ] **Per-line / per-hunk staging** in source control.
- [ ] **Large-file performance** — incremental re-highlighting instead of whole-buffer.
- [ ] **Icon** — a real tomato Icon-Composer icon exists; polish still welcome.

---

## Project structure

```
sleepy/
├─ SleepClaudeApp.swift      App entry: creates + injects the shared @Observable models + menu commands
├─ AppCommands.swift         Menu-bar commands + keyboard shortcuts (File / Edit / View / Run)
├─ AppRouter.swift           Selected workspace panel + sheet routing (so menus can switch tabs too)
├─ ContentView.swift         Root layout, reading the shared models from the environment
├─ Workspace/
│  ├─ Workspace.swift        Open folder + open documents (tabs) + reveal-line requests (source of truth)
│  └─ AddPackageSheet.swift  Detect the package manager + run its add-dependency command
├─ Sidebar/
│  ├─ SidebarTab.swift       The panel enum (Files / Source Control / Search / Assistant)
│  └─ SidebarView.swift      Glass sidebar, tab switching, run controls, Settings/Profile sheets
├─ Settings/
│  ├─ AppSettings.swift      Persisted prefs (theme, font, model, per-provider key access)
│  ├─ Keychain.swift         Keychain wrapper for the API keys (device-only)
│  ├─ SettingsView.swift     Settings sheet (appearance, model picker, per-provider keys)
│  └─ ProfileView.swift      About / workspace info
├─ SourceControl/
│  ├─ GitService.swift       @Observable: status/diff/combinedDiff/commit/branches/stash/fetch/pull/push
│  ├─ SourceControlView.swift   All Changes + files + history + commit | comparison
│  └─ Components/            ChangeRow, GitDiffView (side-by-side/inline), DiffParser
├─ Search/
│  ├─ ProjectSearch.swift    Off-main workspace text scan
│  └─ ProjectSearchView.swift   Results grouped by file
├─ LanguageServer/
│  ├─ LSPClient.swift        JSON-RPC over stdio to a language server
│  ├─ LanguageService.swift  Server registry + diagnostics store (sourcekit-lsp for Swift)
│  ├─ LSPDiagnostic.swift    Diagnostic model
│  └─ ProblemsPanel.swift    Diagnostics list (a tab in the bottom panel)
├─ Terminal/
│  ├─ TerminalSession.swift  @Observable: tabbed PTY shells + Problems/Terminal panel state + split
│  ├─ TerminalSurface.swift  NSViewRepresentable bridge for one tab's terminal view
│  ├─ BottomPanel.swift      VS Code-style drawer: Problems + Terminal tabs, resize, split, maximize
│  └─ RunCommand.swift       Maps the active file/language to a build/run command
├─ Simulator/
│  └─ SimulatorService.swift @Observable: detect Xcode project / Swift package, schemes/devices, build+run
├─ FoldersAndFiles/
│  └─ Components/
│     ├─ MainFilesView.swift   Resizable split: folder pane + editor pane + bottom panel
│     ├─ FolderUI/             FileStructs, FolderView, FileRow, FileIconView (language badges)
│     └─ FilesUI/
│        ├─ FilesView.swift        Tab bar + file header + editor
│        ├─ EditorTabBar.swift     Animated glass tab strip
│        ├─ CodeEditor.swift       SwiftUI wrapper: ⌘S, drives the LSP, passes theme/diagnostics
│        ├─ CodeEditorStruct.swift EditorDocument (load / save / autosave / dirty / language)
│        ├─ CodeEditorView.swift   NSViewRepresentable editor + gutter + highlight + underlines
│        ├─ FilePreviewView.swift  Image / binary preview
│        └─ Syntax/                Language, Theme, SyntaxHighlighting, TreeSitterHighlighter
└─ IntelligenceTab/
   ├─ SlopView.swift          AI chat UI + skill chips
   ├─ ChatModel.swift         Conversation state + streaming
   ├─ AIService.swift         Provider-agnostic streaming (routes to a client; shared SSE driver; OpenAI + Google clients)
   ├─ AIProvider.swift        Providers + model catalog (Anthropic / OpenAI / Google)
   ├─ AnthropicClient.swift   Anthropic Messages API stream
   ├─ AssistantSkill.swift    One-tap canned prompts (Explain / Review / Docs / Tests / Refactor)
   └─ MessageBubble.swift     One chat bubble
```

## Architecture: how it's layered

Shared state lives in `@Observable` model classes created once in `SleepClaudeApp` and injected via
`.environment(...)`: `AppRouter`, `Workspace`, `AppSettings`, `LanguageService`, `TerminalSession`,
and `SimulatorService`. (`GitService` and the chat's `ChatModel` are created locally in their own
views.) The editor itself stays layered so features slot in cleanly:

1. **Model** — `EditorDocument` (`@Observable`) owns one file: text, dirty state, load/save/autosave,
   and its detected `Language`. `Workspace` owns the set of open documents (the tabs).
2. **View** — `CodeEditorView` bridges AppKit's `NSTextView` into SwiftUI. `CodeTextView` draws the
   current-line highlight; `LineNumberRulerView` draws the gutter.
3. **Syntax** — a `SyntaxHighlighting` protocol. `TreeSitterHighlighter` parses with tree-sitter and
   runs a `highlights` query (14 languages); the from-scratch `ScannerHighlighter` covers the rest.
   Either way it writes colors onto `NSTextStorage`, driven by the active `Theme`.
4. **Intelligence** — `LSPClient` talks JSON-RPC to a language server (separate process);
   `LanguageService` stores the diagnostics the editor underlines and the Problems panel lists.

Layers 3 and 4 are independent: highlighting (in-process, instant) and intelligence (LSP, separate
process, async) complement each other rather than compete. Build/run is its own off-main pipeline
(`SimulatorService`) that feeds the same Problems panel via parsed compiler diagnostics.

---

## License

sleepy is released under the [MIT License](LICENSE). You're free to use, modify, and
distribute it — **as long as you keep the copyright notice and license text**, i.e. you
credit this project and its author. See [`LICENSE`](LICENSE) for the full terms.

© 2026 Chuah Cheng Hang
