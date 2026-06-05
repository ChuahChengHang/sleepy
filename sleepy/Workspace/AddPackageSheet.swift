//
//  AddPackageSheet.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI

// The dependency manager for a workspace, detected from its root manifest. Each maps a user-typed
// package spec to the add command for that ecosystem; the command runs in the terminal so its
// output and any errors are visible (and never block the rest of the app).
enum PackageManager: String, Identifiable, CaseIterable {
    case swiftpm, npm, yarn, pnpm, bun, cargo, go, pip

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .swiftpm: "Swift Package"
        case .npm: "npm"
        case .yarn: "Yarn"
        case .pnpm: "pnpm"
        case .bun: "Bun"
        case .cargo: "Cargo"
        case .go: "Go Modules"
        case .pip: "pip"
        }
    }

    var prompt: String {
        switch self {
        case .swiftpm: "Package URL + requirement"
        case .npm, .yarn, .pnpm, .bun: "Package name"
        case .cargo: "Crate name"
        case .go: "Module path"
        case .pip: "Package name"
        }
    }

    var example: String {
        switch self {
        case .swiftpm: "https://github.com/apple/swift-argument-parser --from 1.3.0"
        case .npm, .yarn, .pnpm, .bun: "lodash   (or react@18)"
        case .cargo: "serde   (or serde@1.0)"
        case .go: "github.com/gin-gonic/gin"
        case .pip: "requests   (or requests==2.31)"
        }
    }

    func addCommand(for spec: String) -> String {
        let spec = spec.trimmingCharacters(in: .whitespacesAndNewlines)
        switch self {
        case .swiftpm: return "swift package add-dependency \(spec)"
        case .npm: return "npm install \(spec)"
        case .yarn: return "yarn add \(spec)"
        case .pnpm: return "pnpm add \(spec)"
        case .bun: return "bun add \(spec)"
        case .cargo: return "cargo add \(spec)"
        case .go: return "go get \(spec)"
        case .pip: return "pip install \(spec)"
        }
    }

    static func detect(in folder: URL?) -> PackageManager? {
        guard let folder else { return nil }
        let fileManager = FileManager.default
        func has(_ name: String) -> Bool { fileManager.fileExists(atPath: folder.appendingPathComponent(name).path) }
        if has("Package.swift") { return .swiftpm }
        // A JS/TS project: pick the specific manager from its lockfile (npm is only one of several)
        // before falling back to plain npm for a bare package.json.
        if has("package.json") { return detectJavaScript(in: folder, has: has) }
        if has("Cargo.toml") { return .cargo }
        if has("go.mod") { return .go }
        if has("requirements.txt") || has("pyproject.toml") || has("setup.py") { return .pip }
        return nil
    }

    // Resolve which Node package manager a JS/TS workspace actually uses from its lockfile, so we run
    // the matching add command (yarn/pnpm/bun keep their own lockfiles in sync) instead of defaulting
    // everyone to npm.
    private static func detectJavaScript(in folder: URL, has: (String) -> Bool) -> PackageManager {
        if has("bun.lockb") || has("bun.lock") { return .bun }
        if has("pnpm-lock.yaml") { return .pnpm }
        if has("yarn.lock") { return .yarn }
        return .npm // package-lock.json / npm-shrinkwrap.json, or no lockfile yet.
    }
}

// Prompts for a package and runs the detected manager's add command in the terminal. Presented as a
// sheet from the File menu (File ▸ Add Package Dependency…).
struct AddPackageSheet: View {
    @Environment(Workspace.self) private var workspace
    @Environment(TerminalSession.self) private var terminal
    @Environment(\.dismiss) private var dismiss
    @State private var spec = ""

    var body: some View {
        let manager = PackageManager.detect(in: workspace.folderURL)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "shippingbox.fill").foregroundStyle(.tint)
                Text("Add Package Dependency").font(.headline)
                Spacer()
            }

            if let manager {
                managerForm(manager)
            }else {
                noManifest
            }
        }
        .padding(20)
        .frame(width: 470)
    }

    @ViewBuilder
    private func managerForm(_ manager: PackageManager) -> some View {
        Text("Detected **\(manager.displayName)** in this workspace.")
            .font(.caption)
            .foregroundStyle(.secondary)

        TextField(manager.prompt, text: $spec, axis: .vertical)
            .textFieldStyle(.plain)
            .lineLimit(1...3)
            .padding(10)
            .glassEffect(in: RoundedRectangle(cornerRadius: 12))
            .onSubmit { add(manager) }

        Text("e.g. \(manager.example)")
            .font(.caption2)
            .foregroundStyle(.secondary)

        Text("Runs  \(manager.addCommand(for: spec.isEmpty ? "<package>" : spec))")
            .font(.caption2.monospaced())
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .truncationMode(.middle)

        HStack {
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Add") { add(manager) }
                .keyboardShortcut(.defaultAction)
                .disabled(spec.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var noManifest: some View {
        VStack(alignment: .leading, spacing: 14) {
            ContentUnavailableView {
                Label("No Package Manifest", systemImage: "shippingbox")
            }description: {
                Text("Open a workspace with a Package.swift, package.json, Cargo.toml, go.mod, or requirements.txt to add dependencies. A bare Xcode project (.xcodeproj) manages Swift Packages in Xcode itself.")
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func add(_ manager: PackageManager) {
        let trimmed = spec.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        terminal.run(manager.addCommand(for: trimmed))
        dismiss()
    }
}

#Preview {
    AddPackageSheet()
        .environment(Workspace())
        .environment(TerminalSession())
}
