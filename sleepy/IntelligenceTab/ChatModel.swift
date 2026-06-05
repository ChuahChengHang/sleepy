//
//  ChatModel.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import Observation

@MainActor
@Observable
final class ChatModel {
    struct Message: Identifiable {
        let id = UUID()
        let role: Role
        var text: String
        enum Role { case user, assistant }
    }

    // A snapshot of the workspace handed to the assistant as context: the project root (so we can
    // list and read the project's files), and the open editor tabs with their live buffers. Sendable
    // so the (potentially slow) project walk + file reads run off the main actor.
    struct FileContext: Sendable {
        let folderURL: URL?
        let activeURL: URL?
        let openDocuments: [OpenDocument]

        struct OpenDocument: Sendable {
            let url: URL
            let name: String
            let language: String
            let text: String
        }
    }

    private(set) var messages: [Message] = []
    var input = ""
    private(set) var isStreaming = false
    var errorText: String?

    private var streamTask: Task<Void, Never>?

    var canSend: Bool {
        !isStreaming && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func clear() {
        streamTask?.cancel()
        messages = []
        isStreaming = false
        errorText = nil
    }

    // Cancel the in-flight response but keep the conversation (what the "stop" button should do).
    func stop() {
        streamTask?.cancel()
        isStreaming = false
    }

    // Send whatever the user typed.
    func send(settings: AppSettings, context: FileContext) {
        let prompt = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        input = ""
        dispatch(prompt: prompt, settings: settings, context: context)
    }

    // Run a one-tap skill (a canned prompt) against the focused file.
    func run(skill: AssistantSkill, settings: AppSettings, context: FileContext) {
        dispatch(prompt: skill.prompt, settings: settings, context: context)
    }

    private func dispatch(prompt: String, settings: AppSettings, context: FileContext) {
        guard !isStreaming else { return }
        let model = settings.selectedModel
        let provider = model.provider
        let apiKey = settings.apiKey(for: provider)
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorText = "Add your \(provider.displayName) API key in Settings to use \(model.displayName)."
            return
        }

        errorText = nil
        messages.append(Message(role: .user, text: prompt))
        let reply = Message(role: .assistant, text: "")
        messages.append(reply)
        // Address the reply by id, not by index: `messages` can be mutated (cleared, a new send)
        // while this stream is still draining, and an index would then point at the wrong message.
        let replyID = reply.id

        let history = messages.dropLast().map {
            LLMMessage(role: $0.role == .user ? .user : .assistant, text: $0.text)
        }
        let includeContext = settings.includeActiveFile
        let modelID = model.id

        isStreaming = true
        streamTask = Task {
            // Build the project/file context off the main actor — walking the project tree can be
            // slow on a large repo, and we don't want to stall the UI to assemble a prompt.
            let fileContext = includeContext
                ? await Task.detached { Self.fileContextText(context) }.value
                : nil
            let request = LLMRequest(model: modelID, systemText: Self.systemPrompt, fileContext: fileContext, messages: history)
            do {
                for try await delta in AIService.stream(provider: provider, apiKey: apiKey, request: request) {
                    guard let index = messages.firstIndex(where: { $0.id == replyID }) else { break }
                    messages[index].text += delta
                }
            } catch {
                errorText = error.localizedDescription
                if let index = messages.firstIndex(where: { $0.id == replyID }), messages[index].text.isEmpty {
                    messages.remove(at: index)
                }
            }
            isStreaming = false
        }
    }

    private static let systemPrompt = """
    You are the AI assistant built into sleepy, a native macOS code editor. Be concise and use \
    fenced code blocks for any code. You are given the user's project as context: a listing of every \
    file, plus the actual contents of as many files as fit a budget (open editor tabs first, then the \
    rest of the project). Reason about and reference the whole codebase by project-relative path. When \
    the user says "this file" or "the open file" they mean the focused file. If a file you need wasn't \
    included (large projects are truncated to fit), say which path you'd need rather than guessing.
    """

    // Render the workspace into a context block: the project's file listing plus the real contents of
    // its files (live editor buffers first, then on-disk files) up to a budget. Returns nil when
    // there's nothing to share. Runs off the main actor — it reads from disk.
    nonisolated private static func fileContextText(_ context: FileContext) -> String? {
        guard let root = context.folderURL else { return openFilesOnly(context) }

        var parts: [String] = ["Project: \(root.lastPathComponent)"]

        let tree = projectTree(root: root)
        if !tree.paths.isEmpty {
            var listing = "Project files (\(tree.total) total):\n" + tree.paths.joined(separator: "\n")
            if tree.total > tree.paths.count { listing += "\n… and \(tree.total - tree.paths.count) more" }
            parts.append(listing)
        }

        func relativePath(_ url: URL) -> String {
            let path = url.path
            guard path.hasPrefix(root.path) else { return url.lastPathComponent }
            return String(path.dropFirst(root.path.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }

        if let activeURL = context.activeURL {
            parts.append("Focused file: \(relativePath(activeURL))")
        }

        // Bundle real file contents up to a budget so the assistant can actually read the project,
        // not just see the names. Live editor buffers (open tabs, possibly unsaved) win over disk.
        let totalBudget = 120_000
        let perFile = 20_000
        var used = 0
        var included = Set<String>()
        var blocks: [String] = []

        func add(path: String, language: String, text: String) {
            guard used < totalBudget, !included.contains(path) else { return }
            included.insert(path)
            var body = text.count > perFile ? String(text.prefix(perFile)) : text
            var truncated = text.count > perFile
            if used + body.count > totalBudget {
                body = String(body.prefix(max(0, totalBudget - used)))
                truncated = true
            }
            used += body.count
            blocks.append("\(path):\n```\(language)\n\(body)\(truncated ? "\n… (truncated)" : "")\n```")
        }

        // Open tabs first (focused first).
        let openDocs = context.openDocuments.sorted {
            ($0.url == context.activeURL ? 0 : 1) < ($1.url == context.activeURL ? 0 : 1)
        }
        for doc in openDocs {
            add(path: relativePath(doc.url), language: doc.language.lowercased(), text: doc.text)
        }
        // Then the rest of the project's text files, read from disk.
        for relative in tree.paths where used < totalBudget {
            if included.contains(relative) { continue }
            let url = root.appendingPathComponent(relative)
            guard isTextFile(url), let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            add(path: relative, language: url.pathExtension.lowercased(), text: text)
        }

        if !blocks.isEmpty {
            parts.append("File contents:\n\n" + blocks.joined(separator: "\n\n"))
        }
        return parts.joined(separator: "\n\n")
    }

    // No project folder open — just share the open editor buffers.
    nonisolated private static func openFilesOnly(_ context: FileContext) -> String? {
        let blocks = context.openDocuments.map { doc -> String in
            let body = doc.text.count > 20_000 ? String(doc.text.prefix(20_000)) + "\n… (truncated)" : doc.text
            return "\(doc.name):\n```\(doc.language.lowercased())\n\(body)\n```"
        }
        return blocks.isEmpty ? nil : "Open files:\n\n" + blocks.joined(separator: "\n\n")
    }

    // Cheap text-vs-binary gate for files we read from disk: skip known binary extensions and
    // anything over a quarter-megabyte.
    nonisolated private static func isTextFile(_ url: URL) -> Bool {
        let binary: Set<String> = [
            "png", "jpg", "jpeg", "gif", "bmp", "tiff", "webp", "ico", "icns", "pdf", "zip", "gz",
            "tar", "bz2", "7z", "mp4", "mov", "avi", "mp3", "wav", "aac", "ttf", "otf", "woff",
            "woff2", "eot", "dylib", "a", "o", "so", "bin", "dat", "sqlite", "db", "class", "jar",
            "wasm", "pyc", "xcuserstate",
        ]
        if binary.contains(url.pathExtension.lowercased()) { return false }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return size <= 256_000
    }

    // Walk the project for a listing of its source files (project-relative paths), skipping the noisy
    // build/VCS/dependency directories and capping the count so the prompt stays bounded.
    nonisolated private static func projectTree(root: URL, limit: Int = 500) -> (paths: [String], total: Int) {
        let skipDirs: Set<String> = [
            ".git", ".svn", ".hg", ".build", "build", "DerivedData", ".sleepy-build",
            "node_modules", "Pods", "Carthage", ".next", "dist", "out", "target",
            ".venv", "venv", "__pycache__", ".idea", ".gradle", "vendor", ".cache",
        ]
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return ([], 0) }

        let rootPath = root.path
        var paths: [String] = []
        var total = 0
        for case let url as URL in enumerator {
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDirectory {
                if skipDirs.contains(url.lastPathComponent) { enumerator.skipDescendants() }
                continue
            }
            total += 1
            guard paths.count < limit else { continue }
            var relative = url.path
            if relative.hasPrefix(rootPath) {
                relative = String(relative.dropFirst(rootPath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            }
            paths.append(relative)
        }
        return (paths.sorted(), total)
    }
}
