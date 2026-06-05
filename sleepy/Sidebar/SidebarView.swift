//
//  SidebarView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 29/5/26.
//

import SwiftUI

struct SidebarView: View {
    @Environment(TerminalSession.self) private var terminal
    @Namespace private var namespace
    @State private var isExpanded: Bool = false
    @State private var tintColor: Color = .blue
    @State private var showSettings: Bool = false
    @State private var showProfile: Bool = false
    @Binding var selectedTab: SidebarTab
    var body: some View {
        VStack {
            GlassEffectContainer {
                VStack {
                    Button {
                        select(.files)
                    }label: {
                        Image(systemName: "folder.fill")
                            .frame(width: 50, height: 50)
                            .clipShape(Circle())
                            .font(.system(size: 22))
                            .glassEffect()
                            .glassEffectUnion(id: "sidebarTop", namespace: namespace)
                    }
                    .tint(selectedTab == .files ? tintColor : .white)
                    .scaleEffect(selectedTab == .files ? 1.1 : 1)
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .font(.system(size: 22))
                    .help("Files (⌘1)")
                    if isExpanded {
                        Button {
                            select(.sourceControl)
                        }label: {
                            Image(systemName: "arrow.triangle.branch")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebarTop", namespace: namespace)
                        }
                        .tint(selectedTab == .sourceControl ? tintColor : .white)
                        .scaleEffect(selectedTab == .sourceControl ? 1.1 : 1)
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                        .transition(.scale.combined(with: .opacity))
                        .help("Source Control (⌘2)")
                        Button {
                            select(.search)
                        }label: {
                            Image(systemName: "magnifyingglass")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebarTop", namespace: namespace)
                        }
                        .tint(selectedTab == .search ? tintColor : .white)
                        .scaleEffect(selectedTab == .search ? 1.1 : 1)
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                        .transition(.scale.combined(with: .opacity))
                        .help("Search (⌘3)")
                        Button {
                            select(.intelligence)
                        }label: {
                            Image(systemName: "sparkles.2")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebarTop", namespace: namespace)
                        }
                        .tint(selectedTab == .intelligence ? tintColor : .white)
                        .scaleEffect(selectedTab == .intelligence ? 1.1 : 1)
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                        .transition(.scale.combined(with: .opacity))
                        .help("Assistant (⌘4)")
                    }
                    Spacer()
                }
                VStack {
                    Spacer()
                    Button {
                        showProfile = true
                    }label: {
                        Image(systemName: "person.circle")
                            .frame(width: 50, height: 50)
                            .clipShape(Circle())
                            .font(.system(size: 22))
                            .glassEffect()
                            .glassEffectUnion(id: "sidebarBottom", namespace: namespace)
                    }
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .font(.system(size: 22))
                    .help("Account")
                    if isExpanded {
                        Button {
                            if !terminal.isVisible { select(.files) }
                            terminal.toggle()
                        }label: {
                            Image(systemName: "apple.terminal")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebarBottom", namespace: namespace)
                        }
                        .tint(terminal.isVisible ? tintColor : .white)
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                        .transition(.scale.combined(with: .opacity))
                        .help("Toggle terminal (⌘`)")
                        Button {
                            showSettings = true
                        }label: {
                            Image(systemName: "gearshape.fill")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebarBottom", namespace: namespace)
                        }
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                        .transition(.scale.combined(with: .opacity))
                        .help("Settings (⌘,)")
                    }
                }
            }
        }
        .padding(.vertical)
        .onAppear {
            withAnimation(.smooth(duration: 0.5)) {
                isExpanded = true
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showProfile) {
            ProfileView()
        }
    }

    private func select(_ tab: SidebarTab) {
        withAnimation(.smooth(duration: 0.3)) {
            selectedTab = tab
        }
    }
}

#Preview {
    SidebarView(selectedTab: .constant(.files))
        .environment(TerminalSession())
}
