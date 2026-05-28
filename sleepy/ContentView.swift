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
    @State private var isAnimating: Bool = false
    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0.0, 0.0],
                    [isAnimating ? 0.25 : 0.75, 0.0],
                    [1.0, 0.0],
                    
                    [0.0, isAnimating ? 0.3 : 0.7],
                    [
                        isAnimating ? 0.3 : 0.7,
                        isAnimating ? 0.4 : 0.6
                    ],
                    [1.0, isAnimating ? 0.2 : 0.8],
                    
                    [0.0, 1.0],
                    [isAnimating ? 0.7 : 0.3, 1.0],
                    [1.0, 1.0]
                ],
                colors: [
                    Color(red: 0.03, green: 0.04, blue: 0.07),
                    Color(red: 0.08, green: 0.10, blue: 0.22),
                    Color(red: 0.02, green: 0.06, blue: 0.18),
                    
                    Color(red: 0.05, green: 0.08, blue: 0.14),
                    Color(red: 0.20, green: 0.28, blue: 0.50),
                    Color(red: 0.04, green: 0.16, blue: 0.35),
                    
                    Color(red: 0.02, green: 0.03, blue: 0.06),
                    Color(red: 0.05, green: 0.12, blue: 0.28),
                    Color(red: 0.02, green: 0.05, blue: 0.14)
                ]
            )
            .ignoresSafeArea()
            .blur(radius: 40)
            HStack {
                SidebarView(folderTabSelected: $folderTabSelected, aiTabSelected: $aiTabSelected)
                    .padding(8)
                if folderTabSelected {
                    MainFilesView()
                }else if aiTabSelected {
                    SlopView()
                }
                Spacer()
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

#Preview {
    ContentView()
}
