//
//  ContentView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI

struct ContentView: View {
    @State private var folderTabSelected: Bool = true
    @State private var aiTabSelected: Bool = false

    var body: some View {
        HStack {
            SidebarView(folderTabSelected: $folderTabSelected, aiTabSelected: $aiTabSelected)
                .padding(.vertical, 5)
                .padding(.horizontal, 8)
            if folderTabSelected {
                MainFilesView()
            } else if aiTabSelected {
                SlopView()
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    ZStack {
        AppBackground()
        ContentView()
    }
}
