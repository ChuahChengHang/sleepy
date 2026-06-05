//
//  GitService.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import Observation

// One change in the working tree, as reported by `git status`. A single file can show up
// twice — once staged, once unstaged — so `staged` is part of identity.
struct GitChange: Identifiable, Hashable {
    let path: String
    let code: GitStatusCode
    let staged: Bool

    var id: String { "\(staged)/\(path)" }
    var fileName: String { (path as NSString).lastPathComponent }
}

// One entry in the commit history (from `git log`).
struct GitCommit: Identifiable {
    let hash: String
    let author: String
    let date: String
    let subject: String
    var id: String { hash }
}

enum GitStatusCode {
    case modified, added, deleted, renamed, copied, untracked, unknown

    init(_ char: Character) {
        switch char {
        case "M": self = .modified
        case "A": self = .added
        case "D": self = .deleted
        case "R": self = .renamed
        case "C": self = .copied
        case "?": self = .untracked
        default: self = .unknown
        }
    }

    var badge: String {
        switch self {
        case .modified: "M"
        case .added: "A"
        case .deleted: "D"
        case .renamed: "R"
        case .copied: "C"
        case .untracked: "U"
        case .unknown: "?"
        }
    }

    var color: Color {
        switch self {
        case .modified: .orange
        case .added, .untracked: .green
        case .deleted: .red
        case .renamed, .copied: .blue
        case .unknown: .gray
        }
    }
}

@MainActor
@Observable
final class GitService {
    private(set) var isRepository = false
    private(set) var currentBranch: String?
    private(set) var stagedChanges: [GitChange] = []
    private(set) var unstagedChanges: [GitChange] = []
    // Bumped on every refresh so views can recompute derived state (like a diff) when the
    // working tree changes underneath them.
    private(set) var changeToken = 0
    private(set) var branches: [String] = []
    private(set) var commits: [GitCommit] = []
    private(set) var isBusy = false // a network op (fetch/pull/push) is in flight.
    // How far the current branch is ahead/behind its upstream, and how many stashes exist.
    private(set) var hasUpstream = false
    private(set) var aheadCount = 0
    private(set) var behindCount = 0
    private(set) var stashCount = 0
    var commitMessage = ""
    var amend = false // rewrite the last commit instead of adding a new one.
    var lastError: String?

    private var workspaceURL: URL?

    var hasChanges: Bool { !stagedChanges.isEmpty || !unstagedChanges.isEmpty }
    var changedFileCount: Int { Set((stagedChanges + unstagedChanges).map(\.path)).count }
    var lastCommitSubject: String? { commits.first?.subject }
    var canCommit: Bool {
        (!stagedChanges.isEmpty || amend) &&
        !commitMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func updateWorkspace(_ url: URL?) {
        guard url != workspaceURL else { return }
        workspaceURL = url
        commitMessage = ""
        refresh()
    }

    func contains(_ change: GitChange) -> Bool {
        stagedChanges.contains(change) || unstagedChanges.contains(change)
    }

    func refresh() {
        changeToken += 1
        guard workspaceURL != nil else {
            reset()
            return
        }

        let inside = run(["rev-parse", "--is-inside-work-tree"])
        guard inside.status == 0,
              inside.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "true" else {
            reset()
            return
        }

        isRepository = true
        loadBranch()
        loadStatus()
        loadBranches()
        loadHistory()
        loadSyncState()
        loadStashCount()
    }

    func initRepository() {
        let result = run(["init"])
        guard result.status == 0 else {
            lastError = result.stderr
            return
        }
        refresh()
    }

    func stage(_ change: GitChange) { perform(["add", "--", change.path]) }
    func unstage(_ change: GitChange) { perform(["restore", "--staged", "--", change.path]) }
    func stageAll() { perform(["add", "-A"]) }
    func unstageAll() { perform(["reset"]) }

    func discard(_ change: GitChange) {
        if change.code == .untracked {
            perform(["clean", "-f", "--", change.path])
        }else {
            perform(["checkout", "--", change.path])
        }
    }

    func commit() {
        let message = commitMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        let result = run(amend ? ["commit", "--amend", "-m", message] : ["commit", "-m", message])
        guard result.status == 0 else {
            lastError = result.stderr.isEmpty ? result.stdout : result.stderr
            return
        }
        commitMessage = ""
        amend = false
        refresh()
    }

    // The full patch for a past commit (message + stat + diff), shown in the right pane.
    func show(_ commit: GitCommit) -> String {
        run(["show", "--no-color", commit.hash]).stdout
    }

    // Every working-tree change across the workspace as one unified diff (tracked vs the last
    // commit, plus untracked files rendered whole) — drives the "All Changes" review.
    func combinedDiff() -> String {
        var out = run(["diff", "HEAD"]).stdout
        if out.isEmpty {
            // No commits yet (or nothing tracked-changed): fall back to staged + unstaged.
            out = run(["diff"]).stdout + run(["diff", "--staged"]).stdout
        }
        for change in unstagedChanges where change.code == .untracked {
            out += diff(for: change)
        }
        return out
    }

    // Off-main variants used by the diff pane so a large `git diff` can't stall rendering. We read
    // the bits of @MainActor state we need first, then run the (slow) git processes detached.

    func combinedDiffAsync() async -> String {
        guard let workspaceURL else { return "" }
        let untracked = unstagedChanges.filter { $0.code == .untracked }.map(\.path)
        return await Task.detached {
            var out = Self.runGit(["diff", "HEAD"], in: workspaceURL).stdout
            if out.isEmpty {
                out = Self.runGit(["diff"], in: workspaceURL).stdout + Self.runGit(["diff", "--staged"], in: workspaceURL).stdout
            }
            for path in untracked {
                out += Self.runGit(["diff", "--no-index", "--", "/dev/null", path], in: workspaceURL).stdout
            }
            return out
        }.value
    }

    func diffAsync(for change: GitChange) async -> String {
        guard let workspaceURL else { return "" }
        let path = change.path
        let staged = change.staged
        let untracked = change.code == .untracked
        return await Task.detached {
            let args: [String]
            if untracked {
                args = ["diff", "--no-index", "--", "/dev/null", path]
            }else if staged {
                args = ["diff", "--staged", "--", path]
            }else {
                args = ["diff", "--", path]
            }
            let result = Self.runGit(args, in: workspaceURL)
            if result.stdout.isEmpty && !result.stderr.isEmpty { return result.stderr }
            return result.stdout
        }.value
    }

    func showAsync(_ commit: GitCommit) async -> String {
        guard let workspaceURL else { return "" }
        let hash = commit.hash
        return await Task.detached {
            Self.runGit(["show", "--no-color", hash], in: workspaceURL).stdout
        }.value
    }

    // MARK: - Branches

    func checkout(_ branch: String) { perform(["checkout", branch]) }
    func createBranch(_ name: String) { perform(["checkout", "-b", name]) }

    // MARK: - Stash

    func stash() { perform(["stash", "push", "--include-untracked"]) }
    func stashPop() { perform(["stash", "pop"]) }

    // MARK: - Network (async/off-main so a stalled remote can't freeze the UI)

    func fetch() { runNetwork(["fetch", "--all", "--prune"]) }
    func pull() { runNetwork(["pull", "--ff-only"]) }
    func push() { runNetwork(["push"]) }

    private func runNetwork(_ arguments: [String]) {
        guard !isBusy, let workspaceURL else { return }
        isBusy = true
        Task {
            let result = await Task.detached { Self.runGit(arguments, in: workspaceURL) }.value
            isBusy = false
            if result.status != 0 {
                lastError = result.stderr.isEmpty ? result.stdout : result.stderr
            }
            refresh()
        }
    }

    // Unified diff for one change. Untracked files have no diff target, so we diff them
    // against /dev/null to render the whole file as additions.
    func diff(for change: GitChange) -> String {
        let args: [String]
        if change.code == .untracked {
            args = ["diff", "--no-index", "--", "/dev/null", change.path]
        }else if change.staged {
            args = ["diff", "--staged", "--", change.path]
        }else {
            args = ["diff", "--", change.path]
        }
        let result = run(args)
        if result.stdout.isEmpty && !result.stderr.isEmpty {
            return result.stderr
        }
        return result.stdout
    }

    private func reset() {
        isRepository = false
        currentBranch = nil
        stagedChanges = []
        unstagedChanges = []
        branches = []
        commits = []
        hasUpstream = false
        aheadCount = 0
        behindCount = 0
        stashCount = 0
    }

    // Commits ahead of / behind the upstream. `--left-right --count @{upstream}...HEAD` prints
    // "<behind>\t<ahead>"; if there's no upstream the command fails and we just show nothing.
    private func loadSyncState() {
        let result = run(["rev-list", "--left-right", "--count", "@{upstream}...HEAD"])
        let parts = result.stdout.split(whereSeparator: { $0 == "\t" || $0 == " " }).compactMap { Int($0) }
        if result.status == 0, parts.count == 2 {
            hasUpstream = true
            behindCount = parts[0]
            aheadCount = parts[1]
        }else {
            hasUpstream = false
            behindCount = 0
            aheadCount = 0
        }
    }

    private func loadStashCount() {
        let result = run(["stash", "list"])
        stashCount = result.status == 0 ? result.stdout.split(separator: "\n", omittingEmptySubsequences: true).count : 0
    }

    private func loadBranch() {
        let result = run(["branch", "--show-current"])
        let name = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        currentBranch = name.isEmpty ? nil : name
    }

    private func loadBranches() {
        let result = run(["branch", "--format=%(refname:short)"])
        branches = result.stdout
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    // Recent history, fields split by unit separators so commit subjects can contain anything.
    private func loadHistory() {
        let result = run(["log", "--pretty=format:%h%x1f%an%x1f%ar%x1f%s", "-n", "50"])
        commits = result.stdout.split(separator: "\n").compactMap { line in
            let parts = String(line).components(separatedBy: "\u{1f}")
            guard parts.count == 4 else { return nil }
            return GitCommit(hash: parts[0], author: parts[1], date: parts[2], subject: parts[3])
        }
    }

    private func loadStatus() {
        var staged: [GitChange] = []
        var unstaged: [GitChange] = []

        let result = run(["status", "--porcelain=v1"])
        for line in result.stdout.split(separator: "\n", omittingEmptySubsequences: true) {
            let raw = String(line)
            guard raw.count >= 4 else { continue }

            let chars = Array(raw)
            let x = chars[0] // staged (index) side
            let y = chars[1] // unstaged (worktree) side
            var path = String(raw.dropFirst(3))
            if let arrow = path.range(of: " -> ") { // renames read "old -> new"
                path = String(path[arrow.upperBound...])
            }
            path = unquote(path)

            if x == "?" && y == "?" {
                unstaged.append(GitChange(path: path, code: .untracked, staged: false))
                continue
            }
            if x != " " {
                staged.append(GitChange(path: path, code: GitStatusCode(x), staged: true))
            }
            if y != " " {
                unstaged.append(GitChange(path: path, code: GitStatusCode(y), staged: false))
            }
        }

        stagedChanges = staged
        unstagedChanges = unstaged
    }

    // git wraps paths with unusual characters in double quotes — strip them so the UI shows
    // a plain path.
    private func unquote(_ path: String) -> String {
        guard path.hasPrefix("\"") && path.hasSuffix("\"") && path.count >= 2 else { return path }
        return String(path.dropFirst().dropLast())
    }

    // Run a git command from the current workspace (fast, local commands only).
    private func run(_ arguments: [String]) -> (status: Int32, stdout: String, stderr: String) {
        guard let workspaceURL else { return (1, "", "No workspace selected.") }
        return Self.runGit(arguments, in: workspaceURL)
    }

    // The actual process launch. nonisolated + static so network ops can run it off the main
    // actor via Task.detached. GIT_TERMINAL_PROMPT=0 makes auth fail fast instead of blocking
    // on a hidden credential prompt.
    nonisolated static func runGit(_ arguments: [String], in directory: URL) -> (status: Int32, stdout: String, stderr: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_TERMINAL_PROMPT"] = "0"
        process.environment = environment

        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err

        do {
            try process.run()
        } catch {
            return (1, "", error.localizedDescription)
        }

        // Drain the pipes before waiting so a large diff can't deadlock the buffer.
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        let stdout = String(data: outData, encoding: .utf8) ?? ""
        let stderr = String(data: errData, encoding: .utf8) ?? ""
        return (process.terminationStatus, stdout, stderr)
    }

    private func perform(_ arguments: [String]) {
        let result = run(arguments)
        guard result.status == 0 else {
            lastError = result.stderr.isEmpty ? result.stdout : result.stderr
            return
        }
        refresh()
    }
}
