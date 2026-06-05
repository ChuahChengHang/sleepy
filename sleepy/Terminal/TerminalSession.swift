//
//  TerminalSession.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import SwiftTerm
import Observation

// One terminal tab: its own SwiftTerm PTY running the user's shell, rooted at the workspace. The
// view is created lazily on first mount and then persists so switching tabs keeps scrollback.
@MainActor
final class TerminalTab: Identifiable {
    let id = UUID()
    let title: String

    @ObservationIgnored private(set) var view: LocalProcessTerminalView?
    @ObservationIgnored private var started = false
    @ObservationIgnored private let workingDirectory: URL?
    @ObservationIgnored private var processDelegate: TabProcessDelegate?

    // Called when the shell process exits (e.g. the user types `exit`). The session uses this to
    // close the tab, like VSCode, instead of leaving a dead terminal behind.
    @ObservationIgnored var onTerminate: ((TerminalTab) -> Void)?

    init(title: String, workingDirectory: URL?) {
        self.title = title
        self.workingDirectory = workingDirectory
    }

    var isStarted: Bool { started }

    func processDidTerminate() { onTerminate?(self) }

    func makeView() -> LocalProcessTerminalView {
        ensureStarted()
        return view ?? LocalProcessTerminalView(frame: .zero)
    }

    func send(_ text: String) {
        ensureStarted()
        view?.send(txt: text)
    }

    func clear() { view?.send(txt: "clear\n") }

    private func ensureStarted() {
        guard !started else { return }
        let view = LocalProcessTerminalView(frame: .zero)
        let delegate = TabProcessDelegate(tab: self)
        view.processDelegate = delegate
        self.processDelegate = delegate
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        // Inherit the app's environment and start the shell as a LOGIN shell ("-l"), exactly like
        // Terminal.app. A GUI app launched by launchd only has a stripped PATH, and SwiftTerm's
        // `getEnvironmentVariables` deliberately omits PATH — so a plain shell can't find Homebrew /
        // nvm / pyenv tools (`npm`, `node`, …). The login shell re-sources ~/.zprofile / ~/.zshrc,
        // which rebuilds PATH the way an interactive Terminal session would.
        var environment = ProcessInfo.processInfo.environment
        environment["TERM"] = "xterm-256color"
        environment["COLORTERM"] = "truecolor"
        if environment["LANG"] == nil { environment["LANG"] = "en_US.UTF-8" }
        view.startProcess(
            executable: shell,
            args: ["-l"],
            environment: environment.map { "\($0.key)=\($0.value)" },
            execName: nil,
            currentDirectory: workingDirectory?.path
        )
        self.view = view
        started = true
    }
}

// Owns the embedded terminal as a set of tabs. The interactive shell lives in a "Terminal" tab;
// Run / build commands go to a separate "Run" tab so their output and errors stay out of the
// shell. Shared via the environment so the Run button, simulator, and the drawer all use it, and
// so it survives tab switches.
@MainActor
@Observable
final class TerminalSession {
    // The bottom drawer is a VSCode-style panel with two tabs: Problems and the terminal itself.
    enum BottomTab { case problems, terminal }

    var isVisible = false
    var activePanel: BottomTab = .terminal
    // VSCode-style panel chrome: a drag-resizable height, a maximize toggle, and an optional
    // second pane (split). `splitTab` is held outside `tabs` so it never collides with the active
    // tab (an AppKit terminal view can only be mounted in one place).
    var height: CGFloat = 260
    var isMaximized = false
    private(set) var splitTab: TerminalTab?
    private(set) var tabs: [TerminalTab] = []
    var activeTabID: TerminalTab.ID?

    @ObservationIgnored private var workingDirectory: URL?

    var activeTab: TerminalTab? { tabs.first { $0.id == activeTabID } }
    var isSplit: Bool { splitTab != nil }

    func setWorkspace(_ url: URL?) {
        workingDirectory = url
        // Walk any live shells (including the split pane) over to the new workspace.
        guard let url else { return }
        for tab in tabs where tab.isStarted {
            tab.send("cd \"\(url.path)\" && clear\n")
        }
        if let splitTab, splitTab.isStarted {
            splitTab.send("cd \"\(url.path)\" && clear\n")
        }
    }

    // ⌘` / the toolbar button: hide if the terminal pane is already showing, else reveal it.
    func toggle() {
        if isVisible && activePanel == .terminal {
            isVisible = false
        }else {
            showTerminal()
        }
    }

    func showTerminal() {
        isVisible = true
        activePanel = .terminal
        ensureTab()
    }

    func showProblems() {
        isVisible = true
        activePanel = .problems
    }

    func toggleMaximize() { isMaximized.toggle() }

    // Open or close the second pane. Splitting spins up an independent shell beside the active tab;
    // unsplitting tears that pane down.
    func toggleSplit() {
        if splitTab != nil {
            splitTab = nil
        }else {
            let tab = TerminalTab(title: "Terminal", workingDirectory: workingDirectory)
            tab.onTerminate = { [weak self] in self?.handleTermination($0) }
            splitTab = tab
        }
    }

    func show() { showTerminal() }

    @discardableResult
    func newTab(title: String = "Terminal") -> TerminalTab {
        let tab = TerminalTab(title: title, workingDirectory: workingDirectory)
        tab.onTerminate = { [weak self] in self?.handleTermination($0) }
        tabs.append(tab)
        activeTabID = tab.id
        return tab
    }

    func select(_ tab: TerminalTab) { activeTabID = tab.id }

    func closeTab(_ tab: TerminalTab) {
        tabs.removeAll { $0.id == tab.id }
        if activeTabID == tab.id { activeTabID = tabs.last?.id }
        if tabs.isEmpty {
            isVisible = false
            isMaximized = false
            splitTab = nil
        }
    }

    // Run a command (from the Run button / simulator) in a dedicated "Run" tab so build output
    // and compile errors are isolated from the interactive shell.
    func run(_ command: String) {
        show()
        let runTab = tabs.first { $0.title == "Run" } ?? newTab(title: "Run")
        activeTabID = runTab.id
        runTab.send(command + "\n")
    }

    func clearActive() { activeTab?.clear() }

    private func ensureTab() {
        if tabs.isEmpty { newTab(title: "Terminal") }
        if activeTabID == nil { activeTabID = tabs.first?.id }
    }

    // A tab's shell exited (the user typed `exit`, or it was killed). Tear that pane down: a split
    // pane just collapses; a regular tab closes (which hides the panel when it was the last one).
    func handleTermination(_ tab: TerminalTab) {
        if tab === splitTab {
            splitTab = nil
        }else {
            closeTab(tab)
        }
    }
}

// Bridges SwiftTerm's process-termination callback back to the tab. SwiftTerm's delegate protocol
// lives in another module (so its requirements are nonisolated); this whole class is `nonisolated`
// to satisfy them, then hops to the main actor to run the tab's handler. We only care about the
// process exiting — the other callbacks are no-ops.
nonisolated final class TabProcessDelegate: NSObject, LocalProcessTerminalViewDelegate {
    weak var tab: TerminalTab?

    init(tab: TerminalTab) { self.tab = tab }

    func processTerminated(source: TerminalView, exitCode: Int32?) {
        Task { @MainActor [weak tab] in tab?.processDidTerminate() }
    }

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
}
