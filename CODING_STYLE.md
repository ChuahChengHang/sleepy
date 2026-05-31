# sleepy — Coding Style

This is the house style for `sleepy`. It's written from how the project is *actually* coded,
so if you match what's already here, you're matching this. When in doubt, copy the nearest
existing file.

---

## Formatting

- First thing to do, ```command a, control i```.
- **Indentation** don't matter much as long as it makes sense.
- **Hug the brace.** A closing brace sits directly against the keyword or trailing-closure
  label that follows it — no space before `else`/`catch`/`label:`/`description:`, one space
  before the opening brace:

  ```swift
  if isDirectory {
      // ...
  }else {
      // ...
  }

  do {
      try something()
  }catch {
      print(error)
  }

  Button {
      handleTap()
  }label: {
      Text("Tap")
  }
  ```

- **One major type per file**, and the file is named after it (`SidebarView.swift` →
  `SidebarView`). Helper subclasses can share a file with the thing they support
  (e.g. `CodeTextView` and `LineNumberRulerView` live in `CodeEditorView.swift`).
- **Keep the Xcode file header** (`//  Name.swift / //  sleepy / //  Created by … on …`).
- **Do NOT squeeze everything onto one line.** Let a modifier chain or a function body
  breathe across multiple lines — readability beats compactness.
- **Do NOT split things that belong together.** Arguments that form one logical unit stay on
  the same line as their call. Breaking a single argument across lines — e.g. putting
  `isPresented` on its own line — is **unacceptable**:

  ```swift
  // ✗ no — one argument torn across lines
  .sheet(
      isPresented: $isShown
  ) { SettingsView() }

  // ✓ yes — the call + its argument stay together, the closure breaks below
  .sheet(isPresented: $isShown) {
      SettingsView()
  }
  ```

## SwiftUI views

- View types are named `SomethingView`.
- **State goes at the top of the view**, grouped together, before `body`:

  ```swift
  struct MainFilesView: View {
      @State private var selectedFolderURL: URL?
      @State private var selectedFileURL: URL?
      @State private var folderWidth: CGFloat = 300

      private let minFolderWidth: CGFloat = 200

      var body: some View { ... }
  }
  ```

- **Every view file ends with a `#Preview`.** No exceptions — even a stub gets one.
- **Lean on trailing closures** and the declarative chain. Pull a complex subview out into a
  computed `private var something: some View` when `body` gets noisy (see `MainFilesView.resizeEdge`).

- **UI is glass.** New chrome uses `.glassEffect()`, `GlassEffectContainer`, glass button
  styles, and rounded rectangles — match the existing panels and sidebar.

## Models & state

- Shared/observable state is an **`@Observable final class`** (`FileNode`, `FileExplorer`,
  `EditorDocument`). Add **`@MainActor`** when it touches the UI and does async work
  (like `EditorDocument`).
- **One source of truth.** Views read model state through `@Bindable` / `@Binding`; they don't
  keep a second private copy of the same data.
- **`didSet` for reactive side effects.** When changing a property should trigger something,
  do it in the observer — that's how dirty-tracking and autosave hang off `text`:

  ```swift
  var text: String = "" { didSet { textChanged() } }
  ```

## Control flow

- **`guard … else { return }`** for early exits and precondition checks:

  ```swift
  guard isDirectory else { return }
  guard !isLoaded else { return }
  ```

- **Shorthand optional binding** (`if let x { }`, `guard let x else { }`) — don't repeat the name.

## Errors & debugging

- **Don't swallow failures silently.** Surface them: an error view (`ContentUnavailableView`),
  a thrown error, or a `print(...)` while developing.
- **Casual "why" comments are welcome** where intent isn't obvious:

  ```swift
  document.flush() // flush is cancelling autosave and saving the file.
  ```

## Naming

- `camelCase` for properties and functions, `PascalCase` for types.
- Names say what they are: `selectedFileURL`, `loadChildren()`, `bookmarkCheck()`. Prefer a
  longer clear name over a short cryptic one.

## AppKit

- **Keep AppKit behind an `NSViewRepresentable`.** `NSTextView`, rulers, and subclasses stay
  inside the editor bridge; the rest of the app is SwiftUI and never sees an `NSView`.
- The `Coordinator` is the bridge back to SwiftUI (delegates, callbacks) — wire AppKit events
  to SwiftUI state there.

---

That's the vibe. Consistency with the file you're editing beats following any single rule here.
