//
//  Workspace.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import Observation

// The editor's single source of truth: which folder is open and which files are open as tabs.
// Document lifecycle (load/save/autosave) lives in EditorDocument; this owns the set of them.
@MainActor
@Observable
final class Workspace {
    private(set) var folderURL: URL?
    private(set) var openDocuments: [EditorDocument] = []
    var activeDocumentID: EditorDocument.ID?

    // A pending request to scroll a document to a 1-based line (from a search hit or a
    // diagnostic). The token makes every request distinct so the editor re-fires even when the
    // same line is asked for twice.
    struct RevealTarget: Equatable {
        let documentID: EditorDocument.ID
        let line: Int
        let token: Int
    }
    private(set) var revealTarget: RevealTarget?
    private var revealCounter = 0

    private let bookmarkKey = "directory"

    var activeDocument: EditorDocument? {
        guard let activeDocumentID else { return nil }
        return openDocuments.first { $0.id == activeDocumentID }
    }

    init() {
        restoreBookmark()
    }

    // MARK: - Tabs

    // Open (or focus) a file as a tab. Pass a 1-based `line` to also scroll/flash to that line —
    // used when opening a search result or jumping to a diagnostic.
    func open(_ url: URL, line: Int? = nil) {
        let document: EditorDocument
        if let existing = openDocuments.first(where: { $0.fileURL == url }) {
            document = existing
            activeDocumentID = existing.id
        }else {
            document = EditorDocument(fileURL: url)
            withAnimation(.smooth(duration: 0.25)) {
                openDocuments.append(document)
                activeDocumentID = document.id
            }
        }
        if let line {
            revealCounter += 1
            revealTarget = RevealTarget(documentID: document.id, line: line, token: revealCounter)
        }
    }

    func close(_ document: EditorDocument) {
        document.flush() // flush cancels autosave and writes any pending edits.
        guard let index = openDocuments.firstIndex(where: { $0.id == document.id }) else { return }
        let wasActive = activeDocumentID == document.id
        withAnimation(.smooth(duration: 0.25)) {
            _ = openDocuments.remove(at: index)
        }
        guard wasActive else { return }
        if openDocuments.isEmpty {
            activeDocumentID = nil
        }else {
            // fall onto the tab that slid into this slot, or the new last tab.
            let neighbour = index < openDocuments.count ? openDocuments[index] : openDocuments[openDocuments.count - 1]
            activeDocumentID = neighbour.id
        }
    }

    func activate(_ document: EditorDocument) {
        withAnimation(.smooth(duration: 0.2)) {
            activeDocumentID = document.id
        }
    }

    // MARK: - Workspace folder

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        panel.begin { [weak self] result in
            guard result == .OK, let url = panel.url else { return }
            self?.setFolder(url)
        }
    }

    func setFolder(_ url: URL) {
        do {
            let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        } catch {
            print("Bookmark save failed: \(error)")
        }
        // leaving the previous workspace — drop its open tabs.
        for document in openDocuments { document.flush() }
        openDocuments.removeAll()
        activeDocumentID = nil
        folderURL = url
    }

    private func restoreBookmark() {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        do {
            var isStale = false
            let url = try URL(
                resolvingBookmarkData: data,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            guard !isStale, url.startAccessingSecurityScopedResource() else { return }
            folderURL = url
        } catch {
            print("Bookmark restore failed: \(error)")
        }
    }
}
