//
//  ClassAndStructs.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import Foundation
import Combine


final class FileNode: ObservableObject, Identifiable {

    let id = UUID()
    let url: URL

    @Published var children: [FileNode]? = nil
    @Published var isExpanded: Bool = false

    let isDirectory: Bool

    init(url: URL) {

        self.url = url

        var isDir: ObjCBool = false

        FileManager.default.fileExists(
            atPath: url.path,
            isDirectory: &isDir
        )

        self.isDirectory = isDir.boolValue
    }


    func loadChildren() {

        guard isDirectory else { return }

        if children != nil { return }
        DispatchQueue.global(qos: .userInitiated).async {

            var loadedChildren: [FileNode] = []

            do {
                let urls = try FileManager.default.contentsOfDirectory(
                    at: self.url,
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles]
                )

                for url in urls {
                    autoreleasepool {
                        let node = FileNode(url: url)
                        loadedChildren.append(node)
                    }
                }


                loadedChildren.sort {
                    if $0.isDirectory == $1.isDirectory {
                        return $0.url.lastPathComponent.lowercased()
                            < $1.url.lastPathComponent.lowercased()
                    }

                    return $0.isDirectory && !$1.isDirectory
                }

                DispatchQueue.main.async {
                    self.children = loadedChildren
                }

            } catch {

                print("Failed loading children:", error)
            }
        }
    }
}
