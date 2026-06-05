//
//  RunCommand.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation

// Maps the workspace to a shell command that builds or runs it. Compilation prefers the whole
// project over the open file: a recognised manifest at the root (Package.swift / Cargo.toml /
// go.mod) builds/runs as a project, so a multi-file program compiles together. Otherwise we fall
// back to the active file's compiler/interpreter. Compiled single files emit their binary into
// $TMPDIR and (for Run) execute it. Returns nil when an action doesn't apply (e.g. Build for an
// interpreted script, or Run for a non-runnable file).
enum RunCommand {
    enum Action { case build, run }

    static func command(_ action: Action, for document: EditorDocument?, in folder: URL?) -> String? {
        // Project scope: a recognised manifest at the workspace root.
        if let folder, let project = projectCommand(action, in: folder) { return project }

        // File scope: the open document.
        guard let document, document.fileKind == .text else { return nil }
        let path = quote(document.fileURL.path)
        let out = outputPath(for: document)
        switch document.language {
        case .swift:
            return action == .build ? "swiftc -typecheck \(path)" : "swift \(path)"
        case .c:
            return compiled("clang \(path) -o \(out)", out: out, action: action)
        case .cpp:
            return compiled("clang++ -std=c++17 \(path) -o \(out)", out: out, action: action)
        case .objc:
            return compiled("clang -framework Foundation \(path) -o \(out)", out: out, action: action)
        case .rust:
            return compiled("rustc \(path) -o \(out)", out: out, action: action)
        case .go:
            return action == .build ? "go build \(path)" : "go run \(path)"
        case .java:
            // javac drops .class next to the file; run it with the directory on the classpath.
            let directory = quote(document.fileURL.deletingLastPathComponent().path)
            let className = document.fileURL.deletingPathExtension().lastPathComponent
            return action == .build ? "javac \(path)" : "javac \(path) && java -cp \(directory) \(className)"
        case .python:
            return action == .run ? "python3 \(path)" : nil
        case .ruby:
            return action == .run ? "ruby \(path)" : nil
        case .php:
            return action == .run ? "php \(path)" : nil
        case .lua:
            return action == .run ? "lua \(path)" : nil
        case .javascript:
            return action == .run ? "node \(path)" : nil
        case .typescript:
            return action == .run ? "npx --yes tsx \(path)" : nil
        case .shell:
            return action == .run ? "sh \(path)" : nil
        case .json, .markdown, .html, .css, .yaml, .toml, .plaintext:
            return nil
        }
    }

    // Build/run commands for a recognised project manifest at the workspace root, or nil.
    private static func projectCommand(_ action: Action, in folder: URL) -> String? {
        let fileManager = FileManager.default
        func exists(_ name: String) -> Bool {
            fileManager.fileExists(atPath: folder.appendingPathComponent(name).path)
        }
        if exists("Package.swift") { return action == .build ? "swift build" : "swift run" }
        if exists("Cargo.toml") { return action == .build ? "cargo build" : "cargo run" }
        if exists("go.mod") { return action == .build ? "go build ./..." : "go run ." }
        return nil
    }

    // Compile to a binary; Run additionally executes it.
    private static func compiled(_ compile: String, out: String, action: Action) -> String {
        action == .build ? compile : "\(compile) && \(out)"
    }

    private static func quote(_ path: String) -> String { "\"\(path)\"" }

    // A temp path for a single-file binary, named after the source file (env expands in the shell).
    private static func outputPath(for document: EditorDocument) -> String {
        let base = document.fileURL.deletingPathExtension().lastPathComponent
        return "\"${TMPDIR:-/tmp}/\(base)\""
    }
}
