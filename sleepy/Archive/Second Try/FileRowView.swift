//
//  FileRowView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI

struct FileRowView: View {
    @ObservedObject var node: FileNode
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                if node.isDirectory {
                    Button {
                        node.isExpanded.toggle()
                        
                        if node.isExpanded {
                            node.loadChildren()
                        }
                    } label: {
                        Image(systemName: node.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption)
                    }
                    .buttonStyle(.plain)

                    Image(systemName: "folder")
                } else {
                    Image(systemName: "doc.text")
                        .padding(.leading, 18)
                }

                Text(node.url.lastPathComponent)

                Spacer()
            }

            if node.isExpanded {
                if let children = node.children {
                    ForEach(children) { child in
                        FileRowView(node: child)
                            .padding(.leading, 20)
                    }
                } else {
                    ProgressView()
                        .padding(.leading, 20)
                }
            }
        }
    }
}
