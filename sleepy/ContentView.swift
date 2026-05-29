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
                    Color(red: 0.20, green: 0.16, blue: 0.30),
                    Color(red: 0.25, green: 0.22, blue: 0.45),
                    Color(red: 0.18, green: 0.28, blue: 0.50),
                    
                    Color(red: 0.22, green: 0.20, blue: 0.35),
                    Color(red: 0.40, green: 0.45, blue: 0.75),
                    Color(red: 0.25, green: 0.40, blue: 0.65),
                    
                    Color(red: 0.18, green: 0.16, blue: 0.28),
                    Color(red: 0.22, green: 0.35, blue: 0.55),
                    Color(red: 0.18, green: 0.28, blue: 0.45)
                ]
            )
            .ignoresSafeArea()
            .blur(radius: 20)
            HStack {
                SidebarView(folderTabSelected: $folderTabSelected, aiTabSelected: $aiTabSelected)
                    .padding(.vertical, 5)
                    .padding(.horizontal, 8)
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
