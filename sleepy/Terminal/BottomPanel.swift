//
//  BottomPanel.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI

// The bottom drawer, VSCode-style: a drag handle to resize height, a tab row that switches between
// Problems and the Terminal, maximize, and (for the terminal) the per-shell tab strip + split /
// clear. Content is conditionally rendered for whichever panel tab is active.
struct BottomPanel: View {
    @Environment(TerminalSession.self) private var terminal
    @Environment(LanguageService.self) private var lsp
    @State private var dragStartHeight: CGFloat?

    private let minHeight: CGFloat = 140
    private let maxHeight: CGFloat = 900

    var body: some View {
        VStack(spacing: 0) {
            if !terminal.isMaximized {
                resizeHandle
            }
            header
            content
        }
        .frame(maxWidth: .infinity)
        .frame(height: terminal.isMaximized ? nil : terminal.height, alignment: .top)
        .frame(maxHeight: terminal.isMaximized ? .infinity : nil)
        .background(.black.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(.white.opacity(0.08))
        )
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch terminal.activePanel {
        case .problems:
            ProblemsPanel()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .terminal:
            terminalSurfaces
        }
    }

    @ViewBuilder
    private var terminalSurfaces: some View {
        if let tab = terminal.activeTab {
            HStack(spacing: 0) {
                TerminalSurface(tab: tab)
                    .id(tab.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if let split = terminal.splitTab {
                    Rectangle()
                        .fill(.white.opacity(0.12))
                        .frame(width: 1)
                    TerminalSurface(tab: split)
                        .id(split.id)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }else {
            Spacer()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            panelTab("Problems", systemImage: "exclamationmark.triangle", tab: .problems, badge: lsp.problemCount)
            panelTab("Terminal", systemImage: "terminal", tab: .terminal, badge: 0)

            // Terminal tab chips take the flexible middle and scroll, so the trailing controls never
            // get pushed off the edge.
            if terminal.activePanel == .terminal {
                Divider().frame(height: 14)
                terminalTabs
                    .frame(maxWidth: .infinity, alignment: .leading)
            }else {
                Spacer(minLength: 8)
            }

            if terminal.activePanel == .terminal {
                terminalMenu
            }
            iconButton(terminal.isMaximized ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                       help: terminal.isMaximized ? "Restore" : "Maximize") {
                withAnimation(.smooth(duration: 0.2)) { terminal.toggleMaximize() }
            }
            iconButton("xmark", help: "Hide panel") {
                withAnimation(.smooth(duration: 0.25)) { terminal.isVisible = false }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    // New tab / split / clear, tucked into one overflow menu to keep the header uncluttered.
    private var terminalMenu: some View {
        Menu {
            Button { terminal.newTab() }label: { Label("New Tab", systemImage: "plus") }
            Button { terminal.toggleSplit() }label: {
                Label(terminal.isSplit ? "Unsplit" : "Split Terminal", systemImage: "rectangle.split.2x1")
            }
            Button { terminal.clearActive() }label: { Label("Clear", systemImage: "trash") }
        }label: {
            Image(systemName: "ellipsis")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private func panelTab(_ title: String, systemImage: String, tab: TerminalSession.BottomTab, badge: Int) -> some View {
        let isActive = terminal.activePanel == tab
        return Button {
            if tab == .terminal { terminal.showTerminal() }else { terminal.activePanel = .problems }
        }label: {
            HStack(spacing: 5) {
                Image(systemName: systemImage).font(.caption2)
                Text(title).font(.caption)
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(.red.opacity(0.85)))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 8).fill(isActive ? .white.opacity(0.14) : .clear))
            .foregroundStyle(isActive ? Color.primary : .secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var terminalTabs: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(terminal.tabs) { tab in
                    tabChip(tab)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func tabChip(_ tab: TerminalTab) -> some View {
        let isActive = terminal.activeTabID == tab.id
        return HStack(spacing: 5) {
            Image(systemName: tab.title == "Run" ? "play.circle" : "terminal")
                .font(.caption2)
            Text(tab.title)
                .font(.caption)
            if terminal.tabs.count > 1 {
                Button {
                    terminal.closeTab(tab)
                }label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isActive ? .white.opacity(0.14) : .clear)
        )
        .foregroundStyle(isActive ? Color.primary : .secondary)
        .contentShape(Rectangle())
        .onTapGesture { terminal.select(tab) }
    }

    private func iconButton(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // The grab bar at the top edge — drag up/down to resize the panel.
    private var resizeHandle: some View {
        Capsule()
            .fill(.white.opacity(0.18))
            .frame(width: 36, height: 5)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let start = dragStartHeight ?? terminal.height
                        if dragStartHeight == nil { dragStartHeight = terminal.height }
                        let proposed = (start - value.translation.height).rounded()
                        terminal.height = min(max(proposed, minHeight), maxHeight)
                    }
                    .onEnded { _ in dragStartHeight = nil }
            )
            #if os(macOS)
            .onHover { hovering in
                if hovering { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
            }
            #endif
    }
}

#Preview {
    BottomPanel()
        .environment(TerminalSession())
        .environment(LanguageService())
        .environment(Workspace())
        .padding()
}
