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
    var body: some View {
        VStack {
            if selectedFolderURL != nil {
                Text("Hi")
            }else {
                ContentUnavailableView {
                    Label("No Folder Selected", systemImage: "xmark.circle")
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
                        Text("Select a Folder To Open")
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }
            }
        }
        .alert(isPresented: $selectedFolderFailure) {
            Alert(
                title: Text("Error"),
                message: Text("There was an error while your folder was being selected, please try again.")
            )
        }
        .onAppear {
            //            UserDefaults.standard.removeObject(forKey: "directory")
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
    FolderView(selectedFolderURL: .constant(URL(filePath: "")))
}
