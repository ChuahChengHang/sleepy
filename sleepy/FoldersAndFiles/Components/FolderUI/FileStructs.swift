//
//  FileStructs.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 29/5/26.
//

import SwiftUI
import Observation

@Observable
class FileNode: Identifiable {
    var id: URL { url }
    let url: URL
    let isDirectory: Bool

    var children: [FileNode]? = nil

    var isExpanded = false
    var isLoaded = false

    init(url: URL, isDirectory: Bool) {
        self.url = url
        self.isDirectory = isDirectory
    }
    
    func loadChildren() {
        guard isDirectory else { return }
        guard !isLoaded else { return }

        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )

            children = try urls.map { childURL in
                let values = try childURL.resourceValues(
                    forKeys: [.isDirectoryKey]
                )

                return FileNode(
                    url: childURL,
                    isDirectory: values.isDirectory ?? false
                )
            }
            .sorted {
                if $0.isDirectory != $1.isDirectory {
                    return $0.isDirectory
                }

                return $0.url.lastPathComponent.lowercased()
                    < $1.url.lastPathComponent.lowercased()
            }

            isLoaded = true

        } catch {
            print("Failed loading \(url): \(error)")
        }
    }
}


@Observable
final class FileExplorer {

    var rootNodes: [FileNode] = []
    private(set) var projectURL: URL?

    func loadProject(at projectURL: URL) {
        self.projectURL = projectURL
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: projectURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )

            rootNodes = try urls.map { url in
                let values = try url.resourceValues(
                    forKeys: [.isDirectoryKey]
                )

                return FileNode(
                    url: url,
                    isDirectory: values.isDirectory ?? false
                )
            }
            .sorted {
                if $0.isDirectory != $1.isDirectory {
                    return $0.isDirectory
                }

                return $0.url.lastPathComponent.lowercased()
                    < $1.url.lastPathComponent.lowercased()
            }

        } catch {
            print(error)
        }
    }

    func reload() {
        guard let projectURL else { return }
        loadProject(at: projectURL)
    }

    // MARK: - Mutations (each reloads the tree so the UI reflects the change)

    func createFile(named name: String, in directory: URL) {
        let target = directory.appendingPathComponent(name)
        if !FileManager.default.createFile(atPath: target.path, contents: Data()) {
            print("Couldn't create file at \(target.path)")
        }
        reload()
    }

    func createFolder(named name: String, in directory: URL) {
        do {
            try FileManager.default.createDirectory(at: directory.appendingPathComponent(name), withIntermediateDirectories: false)
        } catch {
            print("Couldn't create folder: \(error)")
        }
        reload()
    }

    func rename(_ url: URL, to newName: String) {
        do {
            try FileManager.default.moveItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent(newName))
        } catch {
            print("Couldn't rename: \(error)")
        }
        reload()
    }

    // Move to Trash rather than hard-delete — recoverable from Finder.
    func delete(_ url: URL) {
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        } catch {
            print("Couldn't delete: \(error)")
        }
        reload()
    }

    func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
