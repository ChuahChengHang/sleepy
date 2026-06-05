//
//  SettingsView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        @Bindable var settings = settings
        VStack(spacing: 0) {
            HStack {
                Text("Settings")
                    .font(.title2)
                    .bold()
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
            }
            .padding()

            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $settings.themeID) {
                        ForEach(Theme.all) { theme in
                            Text(theme.name).tag(theme.id)
                        }
                    }
                    themeSwatches

                    Picker("Font", selection: $settings.fontName) {
                        ForEach(AppSettings.availableFonts, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    Stepper("Font Size: \(Int(settings.fontSize)) pt", value: $settings.fontSize, in: 9...28)
                    Stepper("Tab Width: \(settings.tabWidth) spaces", value: $settings.tabWidth, in: 2...8)
                    Toggle("Soft Wrap Lines", isOn: $settings.softWrap)
                }

                Section("AI Assistant") {
                    Picker("Model", selection: $settings.selectedModelID) {
                        ForEach(AIProvider.allCases) { provider in
                            Section(provider.displayName) {
                                ForEach(AIModelOption.models(for: provider)) { model in
                                    Text(model.displayName).tag(model.id)
                                }
                            }
                        }
                    }
                    Toggle("Share project & open files as context", isOn: $settings.includeActiveFile)
                }

                Section("API Keys") {
                    keyField(.anthropic, text: $settings.anthropicKey)
                    keyField(.openai, text: $settings.openAIKey)
                    keyField(.google, text: $settings.googleKey)
                    Text("Keys are stored on-device in the macOS keychain (this device only, never synced) and are sent only to each provider over HTTPS.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 520, height: 560)
    }

    // A secure field for one provider's key, with a saved/needed indicator, a note when it powers
    // the currently-selected model, and a link to create a key.
    @ViewBuilder
    private func keyField(_ provider: AIProvider, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SecureField(provider.keyFieldLabel, text: text)
            HStack(spacing: 6) {
                Image(systemName: settings.hasKey(for: provider) ? "checkmark.seal.fill" : "key")
                    .foregroundStyle(settings.hasKey(for: provider) ? .green : .secondary)
                Text(settings.hasKey(for: provider) ? "Saved" : "No key")
                    .foregroundStyle(.secondary)
                if settings.selectedModel.provider == provider {
                    Text("· powers \(settings.selectedModel.displayName)")
                        .foregroundStyle(.tint)
                }
                Spacer()
                Link("Get a key", destination: provider.consoleURL)
            }
            .font(.caption)
        }
    }

    private var themeSwatches: some View {
        let theme = settings.theme
        let tokens: [TokenType] = [.keyword, .string, .type, .function, .number, .comment]
        return HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 6)
                .fill(theme.background)
                .frame(width: 28, height: 18)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.secondary.opacity(0.3)))
            ForEach(tokens, id: \.rawValue) { token in
                Circle()
                    .fill(theme.color(for: token))
                    .frame(width: 12, height: 12)
            }
            Spacer()
        }
        .animation(.smooth(duration: 0.25), value: theme.id)
    }
}

#Preview {
    SettingsView()
        .environment(AppSettings())
}
