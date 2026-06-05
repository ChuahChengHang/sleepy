//
//  FilesView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI

struct FilesView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(AppSettings.self) private var settings
    @Environment(LanguageService.self) private var lsp
    @Environment(TerminalSession.self) private var terminal
    @Environment(SimulatorService.self) private var simulator
    var body: some View {
        VStack(spacing: 0) {
            if !workspace.openDocuments.isEmpty {
                EditorTabBar()
                    .padding(.top, 8)
            }
            if let document = workspace.activeDocument {
                fileHeader(document)
                editor(for: document)
                    .id(document.id)
                    .transition(.opacity)
            }else {
                ContentUnavailableView {
                    Label("No File Selected", systemImage: "xmark.circle")
                }description: {
                    Text("Select a file from the workspace to start editing.")
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: workspace.activeDocumentID)
    }

    @ViewBuilder
    private func editor(for document: EditorDocument) -> some View {
        switch document.fileKind {
        case .text:
            CodeEditor(document: document)
        case .image, .binary:
            FilePreviewView(url: document.fileURL)
        }
    }

    private func fileHeader(_ document: EditorDocument) -> some View {
        @Bindable var settings = settings
        return HStack(spacing: 10) {
            Label {
                Text(document.displayName)
                    .bold()
                    .italic()
            } icon: {
                FileIconView(document: document, size: 16)
            }
            if document.isDirty {
                Circle()
                    .fill(.white)
                    .frame(width: 12, height: 12)
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer()
            if simulator.isAvailable {
                simulatorControls(document)
            }
            if document.fileKind == .text {
                Text(document.language.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                // For an Xcode project the simulator owns build/run; otherwise offer per-file /
                // per-package Build (⌘B) and Run (⌘R) buttons here.
                if !simulator.isAvailable {
                    if let buildCommand = RunCommand.command(.build, for: document, in: workspace.folderURL) {
                        Button {
                            document.flush()
                            terminal.run(buildCommand)
                        } label: {
                            Image(systemName: "hammer.fill")
                        }
                        .buttonStyle(.glass)
                        .help("Build (⌘B)")
                    }
                    if let runCommand = RunCommand.command(.run, for: document, in: workspace.folderURL) {
                        Button {
                            document.flush()
                            terminal.run(runCommand)
                        } label: {
                            Image(systemName: "play.fill")
                        }
                        .buttonStyle(.glass)
                        .help("Run (⌘R)")
                    }
                }
                Toggle(isOn: $settings.softWrap) {
                    Image(systemName: "arrow.turn.down.left")
                }
                .toggleStyle(.button)
                .buttonStyle(.glass)
                .help("Soft wrap")
            }
            Button {
                terminal.showProblems()
            } label: {
                Image(systemName: "exclamationmark.triangle")
                    .overlay(alignment: .topTrailing) {
                        if lsp.problemCount > 0 {
                            Text("\(lsp.problemCount)")
                                .font(.system(size: 9, weight: .bold))
                                .padding(2)
                                .background(Circle().fill(.red))
                                .foregroundStyle(.white)
                                .offset(x: 6, y: -6)
                        }
                    }
            }
            .buttonStyle(.glass)
            .help("Problems")
            Button {
                terminal.toggle()
            } label: {
                Image(systemName: "terminal")
            }
            .buttonStyle(.glass)
            .help("Toggle terminal")
            Menu {
                Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([document.fileURL]) }
                Button("Copy Path") { copyPath(document.fileURL) }
                if document.fileKind == .text {
                    Button("Save") { document.flush() }
                }
            }label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .animation(.smooth(duration: 0.2), value: document.isDirty)
    }

    // Scheme + destination picker, an in-place build status pill, and Build / Run-or-Stop controls
    // that drive xcodebuild directly (compile errors land in the Problems panel). Platform-aware:
    // a macOS app runs on "My Mac", an iOS app on the selected simulator. Shown only for an Xcode
    // project.
    @ViewBuilder
    private func simulatorControls(_ document: EditorDocument) -> some View {
        @Bindable var simulator = simulator
        statusPill
        if simulator.needsSimulatorDownload {
            Button {
                simulator.downloadSimulator(in: terminal)
            }label: {
                Label("Get Simulator", systemImage: "arrow.down.circle")
                    .font(.caption)
            }
            .buttonStyle(.glass)
            .help("No iOS simulator runtimes are installed — download one")
        }else {
            Menu {
                Picker("Destination", selection: $simulator.selectedDeviceUDID) {
                    ForEach(simulator.devices) { device in
                        Text(device.name + " · " + device.runtime + (device.isBooted ? " (Booted)" : ""))
                            .tag(Optional(device.udid))
                    }
                }
                if simulator.schemes.count > 1 {
                    Divider()
                    Picker("Scheme", selection: $simulator.selectedScheme) {
                        ForEach(simulator.schemes, id: \.self) { scheme in
                            Text(scheme).tag(Optional(scheme))
                        }
                    }
                }
            }label: {
                HStack(spacing: 5) {
                    Image(systemName: simulator.platform == .macOS ? "macbook" : "iphone")
                    Text(simulator.isPreparing ? "Loading…" : (simulator.selectedDevice?.name ?? "Destination"))
                        .lineLimit(1)
                }
                .font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Button {
                document.flush()
                simulator.build(lsp: lsp)
            }label: {
                Image(systemName: "hammer.fill")
            }
            .buttonStyle(.glass)
            .disabled(!simulator.canRun)
            .help("Build (⌘B)")

            if simulator.isActive {
                Button {
                    simulator.stop()
                }label: {
                    Image(systemName: "stop.fill")
                }
                .buttonStyle(.glass)
                .help("Stop (⌘.)")
            }else {
                Button {
                    document.flush()
                    simulator.run(lsp: lsp)
                }label: {
                    Image(systemName: "play.fill")
                }
                .buttonStyle(.glass)
                .disabled(!simulator.canRun)
                .help("Build & run on \(simulator.selectedDevice?.name ?? "destination") (⌘R)")
            }
        }
    }

    // Reflects the build pipeline's phase; a failed pill jumps to the first error.
    @ViewBuilder
    private var statusPill: some View {
        switch simulator.phase {
        case .idle:
            EmptyView()
        case .building, .launching:
            HStack(spacing: 5) {
                ProgressView().controlSize(.small)
                Text(simulator.phase == .building ? "Building…" : "Launching…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .running:
            HStack(spacing: 5) {
                Circle().fill(.green).frame(width: 7, height: 7)
                Text("Running")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .failed:
            Button {
                jumpToFirstIssue()
            }label: {
                HStack(spacing: 5) {
                    Image(systemName: "xmark.octagon.fill")
                        .foregroundStyle(.red)
                    Text(simulator.errorCount > 0 ? "Build Failed · \(simulator.errorCount)" : "Build Failed")
                        .font(.caption)
                }
            }
            .buttonStyle(.plain)
            .help("Jump to the first build error")
        }
    }

    private func jumpToFirstIssue() {
        guard let issue = simulator.issues.first(where: \.isError) ?? simulator.issues.first else { return }
        workspace.open(issue.url, line: issue.line)
    }

    private func copyPath(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }
}

#Preview {
    FilesView()
        .environment(Workspace())
        .environment(AppSettings())
        .environment(SimulatorService())
}
