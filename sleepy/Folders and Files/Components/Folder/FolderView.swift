//
//  FolderView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI
internal import System

struct FolderView: View {
    @Binding var selectedFolderURL: URL?
    @State private var selectedFolderFailure: Bool = false
    @State private var workspaceFiles = FileExplorer()
    @Binding var selectedFileURL: URL?
    var body: some View {
        VStack {
            if selectedFolderURL != nil {
                VStack(spacing: 8) {
                    Button {
                        let panel = NSOpenPanel()
                        panel.canChooseDirectories = true
                        panel.canChooseFiles = false
                        panel.canCreateDirectories = true
                        panel.allowsMultipleSelection = false
                        
                        panel.begin(completionHandler: { result in
                            if (result == .OK) {
                                do {
                                    UserDefaults.standard.removeObject(forKey: "directory")
                                    let bookmarkData = try panel.url!.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
                                    UserDefaults.standard.set(bookmarkData, forKey: "directory");
                                }catch {
                                    selectedFolderFailure = true
                                }
                                selectedFolderURL = panel.url
                            }else {
                                selectedFolderFailure = true
                            }
                        })
                    }label: {
                        Text("Workspace: \(selectedFolderURL?.lastPathComponent ?? "Untitled")")
                            .bold()
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ScrollView {
                        GlassEffectContainer(spacing: 8) {
                            LazyVStack(alignment: .leading, spacing: 5) {
                                ForEach(workspaceFiles.rootNodes) { node in
                                    FileRow(node: node, selectedFileURL: $selectedFileURL, indent: 0)
                                        .glassEffect(in: RoundedRectangle(cornerRadius: 20))
                                        .transition(.asymmetric(insertion: .opacity, removal: .identity))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .scrollIndicators(.hidden)
                    Spacer()
                }
                .padding(8)
                .alert(isPresented: $selectedFolderFailure) {
                    Alert(
                        title: Text("Error"),
                        message: Text("There was an error while your folder was being selected, please try again.")
                    )
                }
                .onAppear {
                    withAnimation(.smooth(duration: 0.35)) {
                        workspaceFiles.loadProject(at: selectedFolderURL!)
                    }
                }
                .onChange(of: selectedFolderURL) {
                    withAnimation(.smooth(duration: 0.35)) {
                        workspaceFiles.loadProject(at: selectedFolderURL!)
                    }
                }
            }else {
                VStack {
                    ContentUnavailableView {
                        Label("No Workspace", systemImage: "xmark.circle")
                    }description: {
                        Button {
                            let panel = NSOpenPanel()
                            panel.canChooseDirectories = true
                            panel.canChooseFiles = false
                            panel.canCreateDirectories = true
                            panel.allowsMultipleSelection = false
                            
                            panel.begin(completionHandler: { result in
                                if (result == .OK) {
                                    do {
                                        let bookmarkData = try panel.url!.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
                                        UserDefaults.standard.set(bookmarkData, forKey: "directory");
                                    }catch {
                                        selectedFolderFailure = true
                                    }
                                    selectedFolderURL = panel.url
                                }else {
                                    selectedFolderFailure = true
                                }
                            })
                        }label: {
                            Text("Select a Workspace")
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                    }
                }
                .alert(isPresented: $selectedFolderFailure) {
                    Alert(
                        title: Text("Error"),
                        message: Text("There was an error while your folder was being selected, please try again.")
                    )
                }
            }
        }
        .onAppear {
            //                        UserDefaults.standard.removeObject(forKey: "directory")
            bookmarkCheck()
        }
    }
    func bookmarkCheck() {
        guard let bookMarkData = UserDefaults.standard.data(forKey: "directory") else {
            return
        }
        print(bookMarkData)
        do {
            var isStale = false
            let bookMarkUrl = try URL(
                resolvingBookmarkData: bookMarkData,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            
            if isStale {
                return
            }
            
            let accessGranted = bookMarkUrl.startAccessingSecurityScopedResource()
            
            if accessGranted {
                selectedFolderURL = bookMarkUrl
            } else {
                return
            }
        } catch {
            return
        }
    }
}

#Preview {
    FolderView(selectedFolderURL: .constant(URL(filePath: "")), selectedFileURL: .constant(URL(filePath: "")))
}
