# Contributing to sleepy

Thanks for your interest in `sleepy`! This is a young project and a learning-driven one,
so contributions, questions, and suggestions are all welcome. This document explains what
contributors do and how to get going.

## What contributors do

- **Fix bugs** — editing glitches, gutter/line-highlight alignment, file-loading edge cases,
  layout issues with the Liquid Glass panels.
- **Build roadmap features** — see the [Roadmap in the README](README.md#roadmap--to-do).
  The big ones are syntax highlighting (tree-sitter), language detection, and LSP.
- **Improve the editor internals** — performance on large files, encoding handling,
  undo behavior, scroll/selection correctness.
- **Polish the UI** — animations, theming, accessibility, the file tree, settings/profile screens.
- **Write docs** — clarify how a layer works, document a tricky AppKit/TextKit detail you hit.
- **Report issues** — a clear bug report with steps to reproduce is a real contribution.

You don't need to ask permission to start on something small. For larger features (anything
on the roadmap), open an issue first so we can agree on the approach before you write a lot of code.

## Getting set up

1. Make sure you have **macOS 26+** and **Xcode 26+** (Swift 6 toolchain).
2. Fork and clone the repo.
3. Open `sleepyClaude.xcodeproj`, select the **sleepyClaude** scheme → **My Mac**, and press **⌘R**.
4. Pick a workspace folder when prompted, and start poking around.

## Where things live

Read [`README.md` → Project structure](README.md#project-structure) for the file map, and
[`README.md` → Architecture](README.md#architecture-how-the-editor-is-layered) for the layering.
The short version:

- **Document logic** (load/save/autosave/dirty) → `CodeEditorStruct.swift` (`EditorDocument`).
- **SwiftUI ↔ AppKit editor bridge** → `CodeEditorView.swift`
  (`CodeEditorView`, `CodeTextView`, `LineNumberRulerView`).
- **SwiftUI editor host / shortcuts** → `CodeEditor.swift`.
- **File tree** → `FolderUI/` (`FileStructs.swift`, `FolderView.swift`, `FileRow.swift`).

If you're adding a new capability, figure out which **layer** it belongs to first:

| You want to add… | Layer | Touch |
| --- | --- | --- |
| A new on-screen editor behavior (e.g. bracket matching) | View | `CodeEditorView.swift` / `CodeTextView` |
| File/document behavior (e.g. encoding choice) | Model | `EditorDocument` |
| Syntax highlighting | Syntax (new) | a new highlighter that writes to `NSTextStorage` |
| Diagnostics / completion | Intelligence (new) | a new LSP client, kept separate from the view |

## Coding conventions

For the full house style — formatting, brace style, naming, the works — see
[`CODING_STYLE.md`](CODING_STYLE.md). The essentials:

- **SwiftUI + Observation.** State lives in `@Observable` model classes (`EditorDocument`,
  `FileExplorer`); views stay declarative. Use `@State` / `@Bindable` / `@Binding` as the
  existing code does.
- **Keep AppKit behind a representable.** AppKit (`NSTextView`, rulers, etc.) is wrapped by
  `NSViewRepresentable`; the rest of the app stays in SwiftUI. Don't leak `NSView`s upward.
- **Match the surrounding style** — naming, spacing, and file layout. New types get their own
  clearly named file in the matching folder.
- **No silent failures.** File and process errors should surface (an error view, a logged
  message), not be swallowed.
- **Be mindful of the sandbox.** File access goes through security-scoped bookmarks today.
  Anything that spawns an external process (LSP) will need the sandbox rethought — flag it in
  your PR.
- **Test on a real file**, not just the SwiftUI preview, before opening a PR — open it, edit,
  save, scroll, switch files.

## Submitting changes

1. Branch off `main` with a descriptive name (`fix/gutter-alignment`, `feat/tree-sitter`).
2. Keep each PR focused on one thing.
3. Make sure the project **builds with no errors or new warnings** in Xcode.
4. Write a clear PR description: what changed, why, and how you verified it. Screenshots or a
   short clip help a lot for UI changes.
5. Link the issue it addresses, if there is one.
6. Commits must have a meaningful commit title **OR** your PR will be rejected *swiftly*.

## Good first issues

If you're looking for a place to start:

- Wire up the **Reveal in Finder** / **Save** editor context menu.
- Handle **non-text files** gracefully (show a message or preview instead of an error).
- Make the gutter width **auto-size** to the line count for large files.
- Add a **soft-wrap toggle** for the editor.
- Hook up the **Settings** and **profile** buttons in the sidebar.

## Licensing of contributions

sleepy is licensed under the [MIT License](LICENSE). By submitting a contribution, you agree
that your contribution is licensed under the same terms.

---

Welcome aboard, and have fun building. 🍅
