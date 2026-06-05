//
//  AppCommands.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI

// The macOS menu-bar commands and their keyboard shortcuts. Holds references to the shared
// @Observable models (created in SleepClaudeApp) so each menu item drives the same state the
// views do; titles and enabled-state track those models.
struct AppCommands: Commands {
    let router: AppRouter
    let workspace: Workspace
    let terminal: TerminalSession
    let simulator: SimulatorService
    let languageService: LanguageService

    var body: some Commands {
        // File
        CommandGroup(after: .newItem) {
            Button("Open Folder…") { workspace.chooseFolder() }
                .keyboardShortcut("o", modifiers: .command)
            Button("Add Package Dependency…") { router.showAddPackage = true }
            Divider()
            Button("Save") { workspace.activeDocument?.flush() }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(workspace.activeDocument == nil)
            Button("Close Tab") {
                if let document = workspace.activeDocument { workspace.close(document) }
            }
            .keyboardShortcut("w", modifiers: .command)
            .disabled(workspace.activeDocument == nil)
        }

        // Edit — keep SwiftUI's built-in undo/cut/copy/paste/find, add project-wide search.
        CommandGroup(after: .textEditing) {
            Button("Find in Files…") { router.selectedTab = .search }
                .keyboardShortcut("f", modifiers: [.command, .shift])
        }

        // Navigate between the workspace panels.
        CommandMenu("View") {
            Button("Files") { router.selectedTab = .files }
                .keyboardShortcut("1", modifiers: .command)
            Button("Source Control") { router.selectedTab = .sourceControl }
                .keyboardShortcut("2", modifiers: .command)
            Button("Search") { router.selectedTab = .search }
                .keyboardShortcut("3", modifiers: .command)
            Button("Assistant") { router.selectedTab = .intelligence }
                .keyboardShortcut("4", modifiers: .command)
            Divider()
            Button(terminal.isVisible ? "Hide Terminal" : "Show Terminal") {
                if !terminal.isVisible { router.selectedTab = .files }
                terminal.toggle()
            }
            .keyboardShortcut("`", modifiers: .command)
            Button("Problems") {
                router.selectedTab = .files
                terminal.showProblems()
            }
            .keyboardShortcut("m", modifiers: [.command, .shift])
            Button("Clear Terminal") { terminal.clearActive() }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(!showingTerminal)
            Button(terminal.isSplit ? "Unsplit Terminal" : "Split Terminal") { terminal.toggleSplit() }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(!showingTerminal)
        }

        // Build & run: the simulator for an Xcode project, otherwise the package/active file.
        // Mirrors Xcode — Build (⌘B) compiles, Run (⌘R) launches, Stop (⌘.) cancels.
        CommandMenu("Run") {
            Button("Build") { build() }
                .keyboardShortcut("b", modifiers: .command)
                .disabled(!canBuild)
            Button("Run") { run() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(!canRun)
            Button("Stop") { simulator.stop() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(!simulator.isActive)
        }
    }

    // The terminal pane (not the Problems pane) is the one showing — gates clear/split.
    private var showingTerminal: Bool {
        terminal.isVisible && terminal.activePanel == .terminal
    }

    // For an Xcode project the simulator owns build/run; otherwise it's the package/file command.
    private var canBuild: Bool {
        if simulator.isAvailable { return simulator.canRun }
        return fileCommand(.build) != nil
    }

    private var canRun: Bool {
        if simulator.isAvailable { return simulator.canRun }
        return fileCommand(.run) != nil
    }

    private func fileCommand(_ action: RunCommand.Action) -> String? {
        RunCommand.command(action, for: workspace.activeDocument, in: workspace.folderURL)
    }

    private func build() {
        if simulator.isAvailable {
            if simulator.canRun { simulator.build(lsp: languageService) }
            return
        }
        workspace.activeDocument?.flush()
        if let command = fileCommand(.build) { terminal.run(command) }
    }

    private func run() {
        if simulator.isAvailable {
            if simulator.canRun { simulator.run(lsp: languageService) }
            return
        }
        workspace.activeDocument?.flush()
        if let command = fileCommand(.run) { terminal.run(command) }
    }
}
