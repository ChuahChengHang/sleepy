//
//  ProjectSearch.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import Observation

// One matching line found during a project-wide search. Sendable so the scan can run off the
// main actor and hand results back.
struct SearchHit: Identifiable, Sendable {
    let id = UUID()
    let url: URL
    let lineNumber: Int
    let line: String
    var fileName: String { url.lastPathComponent }
}

@MainActor
@Observable
final class ProjectSearch {
    var query = ""
    private(set) var hits: [SearchHit] = []
    private(set) var isSearching = false
    private(set) var didSearch = false

    private var task: Task<Void, Never>?
    private let maxHits = 300

    func search(in folder: URL?) {
        task?.cancel()
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let folder, needle.count >= 2 else {
            hits = []
            didSearch = false
            isSearching = false
            return
        }

        isSearching = true
        let limit = maxHits
        task = Task { [weak self] in
            let found = await Self.scan(folder: folder, needle: needle, limit: limit)
            guard !Task.isCancelled else { return }
            self?.hits = found
            self?.isSearching = false
            self?.didSearch = true
        }
    }

    func clear() {
        task?.cancel()
        query = ""
        hits = []
        didSearch = false
        isSearching = false
    }

    // Walk the workspace, reading text files and collecting lines that contain the needle.
    // Skips hidden dirs, .git, oversized files, and anything that doesn't decode as UTF-8.
    nonisolated private static func scan(folder: URL, needle: String, limit: Int) async -> [SearchHit] {
        let manager = FileManager.default
        guard let enumerator = manager.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var hits: [SearchHit] = []
        let lowercaseNeedle = needle.lowercased()

        while let item = enumerator.nextObject() {
            if Task.isCancelled { break }
            guard let url = item as? URL else { continue }
            if url.pathComponents.contains(".git") { continue }

            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true else { continue }
            if let size = values?.fileSize, size > 2_000_000 { continue } // skip big/binary files.

            guard let contents = try? String(contentsOf: url, encoding: .utf8) else { continue }

            var lineNumber = 0
            contents.enumerateLines { line, stop in
                lineNumber += 1
                if line.lowercased().contains(lowercaseNeedle) {
                    hits.append(SearchHit(url: url, lineNumber: lineNumber, line: line.trimmingCharacters(in: .whitespaces)))
                    if hits.count >= limit { stop = true }
                }
            }
            if hits.count >= limit { break }
        }
        return hits
    }
}
