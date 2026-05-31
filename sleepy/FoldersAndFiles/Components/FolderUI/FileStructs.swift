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

    func loadProject(at projectURL: URL) {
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
}
