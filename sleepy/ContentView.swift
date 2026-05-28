//
//  ContentView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI

struct ContentView: View {
    @Namespace private var namespace
    @State private var isExpanded: Bool = false
    @State private var tintColor: Color = .blue
    @State private var folderTabSelected: Bool = true
    @State private var aiTabSelected: Bool = false
    @State private var isAnimating: Bool = false
    var body: some View {
        ZStack {
            MeshGradient(width: 3, height: 3,
                         points: [
                            [0.0, 0.0],
                            [isAnimating ? 0.4 : 0.6, 0.0],
                            [1.0, 0.0],
                            
                            [0.0, isAnimating ? 0.4 : 0.6],
                            [isAnimating ? 0.35 : 0.65, isAnimating ? 0.35 : 0.65],
                            [1.0, isAnimating ? 0.3 : 0.7],
                            
                            [0.0, 1.0],
                            [isAnimating ? 0.6 : 0.4, 1.0],
                            [1.0, 1.0]
                         ],
                         colors: [
                            Color(red: 0.08, green: 0.09, blue: 0.12),
                            Color(red: 0.11, green: 0.12, blue: 0.18),
                            Color(red: 0.07, green: 0.10, blue: 0.20),
                            
                            Color(red: 0.10, green: 0.11, blue: 0.16),
                            Color(red: 0.15, green: 0.20, blue: 0.35),
                            Color(red: 0.08, green: 0.15, blue: 0.28),
                            
                            Color(red: 0.06, green: 0.07, blue: 0.10),
                            Color(red: 0.09, green: 0.14, blue: 0.24),
                            Color(red: 0.05, green: 0.08, blue: 0.16)
                         ]
            )
            .ignoresSafeArea()
            HStack {
                GlassEffectContainer {
                    VStack {
                        Button {
                            folderTabSelected = true
                            aiTabSelected = false
                        }label: {
                            Image(systemName: "folder.fill")
                                .frame(width: 50, height: 50)
                                .clipShape(Circle())
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebar", namespace: namespace)
                        }
                        .tint(folderTabSelected ? tintColor : .white)
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                        if isExpanded {
                            Button {
                                folderTabSelected = false
                                aiTabSelected = true
                            }label: {
                                Image(systemName: "sparkles.2")
                                    .frame(width: 50, height: 50)
                                    .font(.system(size: 22))
                                    .glassEffect()
                                    .glassEffectUnion(id: "sidebar", namespace: namespace)
                            }
                            .tint(aiTabSelected ? tintColor : .white)
                            .frame(width: 50, height: 50)
                            .clipShape(Circle())
                            .font(.system(size: 22))
                        }
                        Spacer()
                    }
                }
                .padding(8)
                if folderTabSelected {
                    FilesView()
                }else if aiTabSelected {
                    SlopView()
                }
                Spacer()
            }
        }
        .onAppear {
            withAnimation {
                isExpanded = true
            }
            isAnimating = true
        }
    }
}

#Preview {
    ContentView()
}
