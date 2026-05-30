//
//  RootView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI

struct RootView: View {
    @State private var showContent = false

    var body: some View {
        ZStack {
            AppBackground()

            if showContent {
                ContentView()
                    .transition(.opacity)
            } else {
                LaunchView()
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            try? await Task.sleep(for: .seconds(2.0))
            withAnimation(.smooth(duration: 0.6)) {
                showContent = true
            }
        }
    }
}

#Preview {
    RootView()
}
