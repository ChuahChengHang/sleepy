//
//  ContentView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI

struct ContentView: View {
    @Environment(AppRouter.self) private var router
    @Environment(Workspace.self) private var workspace

    var body: some View {
        @Bindable var router = router
        HStack(spacing: 0) {
            SidebarView(selectedTab: $router.selectedTab)
                .padding(.vertical, 5)
                .padding(.horizontal, 8)
            Group {
                switch router.selectedTab {
                case .files:
                    MainFilesView()
                case .sourceControl:
                    SourceControlView()
                case .search:
                    ProjectSearchView()
                case .intelligence:
                    SlopView()
                }
            }
            // Distinct identity per tab so switching cross-fades with a frosted blur-replace
            // (liquid-glass-feeling) transition rather than a hard cut.
            .id(router.selectedTab)
            .transition(.blurReplace)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: workspace.revealTarget) { _, target in
            // A search hit / diagnostic asked to reveal a line — bring the editor forward.
            if target != nil {
                withAnimation(.smooth(duration: 0.25)) { router.selectedTab = .files }
            }
        }
        .sheet(isPresented: $router.showAddPackage) {
            AddPackageSheet()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppRouter())
        .environment(Workspace())
        .environment(AppSettings())
        .environment(LanguageService())
        .environment(TerminalSession())
        .environment(SimulatorService())
}
