//
//  SlopView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI

struct SlopView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(Workspace.self) private var workspace
    @State private var chat = ChatModel()
    var body: some View {
        RoundedRectangle(cornerRadius: 40)
            .fill(.ultraThinMaterial)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassEffect(in: RoundedRectangle(cornerRadius: 40))
            .overlay(content)
            .padding(.vertical)
    }

    private var content: some View {
        VStack(spacing: 10) {
            header
            if chat.messages.isEmpty {
                emptyState
            }else {
                conversation
            }
            if let error = chat.errorText {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            skillBar
            inputBar
        }
        .padding(12)
        .animation(.smooth(duration: 0.25), value: chat.messages.count)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .foregroundStyle(.tint)
            Text("Assistant")
                .font(.headline)
            Spacer()
            modelPicker
            if !chat.messages.isEmpty {
                Button {
                    chat.clear()
                }label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .help("Clear conversation")
            }
        }
    }

    // Pick the model — and provider — to chat with, grouped by company. Models whose provider has
    // no key are marked so the user knows to add one in Settings.
    private var modelPicker: some View {
        Menu {
            ForEach(AIProvider.allCases) { provider in
                Section(provider.displayName) {
                    ForEach(AIModelOption.models(for: provider)) { model in
                        Button {
                            settings.selectedModelID = model.id
                        }label: {
                            HStack {
                                if settings.selectedModelID == model.id { Image(systemName: "checkmark") }
                                Text(model.displayName)
                                if !settings.hasKey(for: provider) { Text("(needs key)") }
                            }
                        }
                    }
                }
            }
        }label: {
            HStack(spacing: 5) {
                Text(settings.selectedModel.displayName)
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .glassEffect(in: Capsule())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Choose model")
    }

    // One-tap actions that operate on the focused file.
    private var skillBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(AssistantSkill.all) { skill in
                    Button {
                        chat.run(skill: skill, settings: settings, context: fileContext)
                    }label: {
                        Label(skill.title, systemImage: skill.systemImage)
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .glassEffect(in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(skill.prompt)
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
        .disabled(chat.isStreaming || !settings.hasKeyForSelectedModel || !hasActiveTextFile)
        .opacity((settings.hasKeyForSelectedModel && hasActiveTextFile) ? 1 : 0.5)
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(chat.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .onChange(of: chat.messages.last?.text) {
                if let last = chat.messages.last {
                    withAnimation(.smooth(duration: 0.2)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack {
            Spacer()
            ContentUnavailableView {
                Label("Ask About Your Code", systemImage: "sparkles")
            }description: {
                Text(settings.hasKeyForSelectedModel
                     ? "Chat with \(settings.selectedModel.displayName). Your project and open files are shared as context — or try a quick action below."
                     : "Add a \(settings.selectedModel.provider.displayName) API key in Settings to start.")
            }
            Spacer()
        }
    }

    private var inputBar: some View {
        @Bindable var chat = chat
        return HStack(spacing: 8) {
            TextField("Message the assistant…", text: $chat.input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassEffect(in: RoundedRectangle(cornerRadius: 20))
                .onSubmit(send)

            Button {
                send()
            }label: {
                Image(systemName: chat.isStreaming ? "stop.circle.fill" : "arrow.up.circle.fill")
                    .font(.system(size: 28))
                    .symbolEffect(.pulse, isActive: chat.isStreaming)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .disabled(!chat.canSend && !chat.isStreaming)
            .keyboardShortcut(.return, modifiers: .command)
        }
    }

    private func send() {
        if chat.isStreaming {
            chat.stop()
            return
        }
        chat.send(settings: settings, context: fileContext)
    }

    // Skills operate on the focused file, so they're only meaningful when a text file is open.
    private var hasActiveTextFile: Bool { workspace.activeDocument?.fileKind == .text }

    // Snapshot of the open editor tabs (the "file views") for the assistant: the focused text file's
    // contents plus the names of every open tab, so it can reference what the user is looking at.
    private var fileContext: ChatModel.FileContext {
        let docs = workspace.openDocuments
            .filter { $0.fileKind == .text }
            .map { ChatModel.FileContext.OpenDocument(url: $0.fileURL, name: $0.displayName, language: $0.language.rawValue, text: $0.text) }
        return ChatModel.FileContext(
            folderURL: workspace.folderURL,
            activeURL: workspace.activeDocument?.fileURL,
            openDocuments: docs
        )
    }
}

#Preview {
    SlopView()
        .environment(AppSettings())
        .environment(Workspace())
}
