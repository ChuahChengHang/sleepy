//
//  sleepyApp.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI

@main
struct SleepClaudeApp: App {
    @State private var router = AppRouter()
    @State private var workspace = Workspace()
    @State private var settings = AppSettings()
    @State private var languageService = LanguageService()
    @State private var terminal = TerminalSession()
    @State private var simulator = SimulatorService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(router)
                .environment(workspace)
                .environment(settings)
                .environment(languageService)
                .environment(terminal)
                .environment(simulator)
                .task(id: workspace.folderURL) {
                    terminal.setWorkspace(workspace.folderURL)
                    simulator.setWorkspace(workspace.folderURL)
                    await languageService.setWorkspace(workspace.folderURL)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            AppCommands(router: router, workspace: workspace, terminal: terminal, simulator: simulator, languageService: languageService)
        }
    }
}
