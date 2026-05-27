//
//  ContentView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI

struct SelectDirectoryView: View {
    @State var selectedFolderURL: URL?
    @State private var selectedFolderFailure: Bool = false
    @State private var success: Bool = false
    var body: some View {
        if !success {
            VStack {
                Text("Select your Directory:")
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
                    success = true
                }label: {
                    Text("Select")
                }
                .buttonBorderShape(.capsule)
                .buttonStyle(.glassProminent)
            }
            .alert(isPresented: $selectedFolderFailure) {
                Alert(
                    title: Text("Error"),
                    message: Text("There was an error, please try again!")
                )
            }
        }else {
            EditorView()
        }
    }
}

#Preview {
    SelectDirectoryView()
}
