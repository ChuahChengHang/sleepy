//
//  EditorTabBar.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct EditorTabBar: View {
    @Environment(Workspace.self) private var workspace
    @Namespace private var namespace
    var body: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(workspace.openDocuments) { document in
                        TabChip(document: document, isActive: workspace.activeDocumentID == document.id, namespace: namespace)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
        }
        .scrollIndicators(.hidden)
    }
}

private struct TabChip: View {
    @Environment(Workspace.self) private var workspace
    @Bindable var document: EditorDocument
    let isActive: Bool
    let namespace: Namespace.ID
    @State private var isHovering = false
    var body: some View {
        HStack(spacing: 6) {
            Button {
                workspace.activate(document)
            }label: {
                HStack(spacing: 6) {
                    FileIconView(document: document, size: 14)
                    Text(document.displayName)
                        .lineLimit(1)
                        .font(.callout)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                workspace.close(document)
            }label: {
                Image(systemName: document.isDirty ? "circle.fill" : "xmark")
                    .font(.system(size: document.isDirty ? 8 : 10))
                    .foregroundStyle(document.isDirty ? Color.accentColor : .secondary)
                    .frame(width: 16, height: 16)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .glassEffect(.regular.tint(isActive ? Color.accentColor.opacity(0.25) : nil), in: Capsule())
        .overlay(alignment: .bottom) {
            if isActive {
                Capsule()
                    .fill(Color.accentColor)
                    .frame(height: 2)
                    .padding(.horizontal, 14)
                    .matchedGeometryEffect(id: "activeTab", in: namespace)
            }
        }
        .scaleEffect(isHovering && !isActive ? 1.04 : 1)
        .onHover { isHovering = $0 }
        .animation(.smooth(duration: 0.25), value: isActive)
        .animation(.smooth(duration: 0.2), value: document.isDirty)
        .animation(.smooth(duration: 0.15), value: isHovering)
    }
}

#Preview {
    EditorTabBar()
        .environment(Workspace())
        .frame(width: 400)
}
