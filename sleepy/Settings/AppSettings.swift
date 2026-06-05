//
//  AppSettings.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import AppKit
import Observation

// User preferences. Plain prefs live in UserDefaults; API keys live in the keychain (one per
// provider). didSet persists each change — observers don't fire during init, so loading is
// side-effect free.
@MainActor
@Observable
final class AppSettings {
    var themeID: String { didSet { defaults.set(themeID, forKey: "themeID") } }
    var fontName: String { didSet { defaults.set(fontName, forKey: "fontName") } }
    var fontSize: Double { didSet { defaults.set(fontSize, forKey: "fontSize") } }
    var tabWidth: Int { didSet { defaults.set(tabWidth, forKey: "tabWidth") } }
    var softWrap: Bool { didSet { defaults.set(softWrap, forKey: "softWrap") } }
    // The selected model is identified by its API id (e.g. "gpt-4o"); the provider comes with it.
    var selectedModelID: String { didSet { defaults.set(selectedModelID, forKey: "selectedModelID") } }
    var includeActiveFile: Bool { didSet { defaults.set(includeActiveFile, forKey: "includeActiveFile") } }

    // One key per provider, each persisted to its own keychain account.
    var anthropicKey: String { didSet { Keychain.save(anthropicKey, for: AIProvider.anthropic.keychainAccount) } }
    var openAIKey: String { didSet { Keychain.save(openAIKey, for: AIProvider.openai.keychainAccount) } }
    var googleKey: String { didSet { Keychain.save(googleKey, for: AIProvider.google.keychainAccount) } }

    private let defaults = UserDefaults.standard

    var theme: Theme { Theme.theme(id: themeID) }
    var selectedModel: AIModelOption { AIModelOption.option(id: selectedModelID) ?? .default }

    func apiKey(for provider: AIProvider) -> String {
        switch provider {
        case .anthropic: anthropicKey
        case .openai: openAIKey
        case .google: googleKey
        }
    }

    func hasKey(for provider: AIProvider) -> Bool {
        !apiKey(for: provider).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasKeyForSelectedModel: Bool { hasKey(for: selectedModel.provider) }

    var editorFont: NSFont {
        NSFont(name: fontName, size: fontSize) ?? .monospacedSystemFont(ofSize: fontSize, weight: .regular)
    }

    // Common monospaced faces shipped on macOS, for the font picker.
    static let availableFonts = ["Menlo", "SF Mono", "Monaco", "Courier New", "Andale Mono"]

    init() {
        themeID = defaults.string(forKey: "themeID") ?? Theme.midnight.id
        fontName = defaults.string(forKey: "fontName") ?? "Menlo"
        fontSize = defaults.object(forKey: "fontSize") as? Double ?? 13
        tabWidth = defaults.object(forKey: "tabWidth") as? Int ?? 4
        softWrap = defaults.object(forKey: "softWrap") as? Bool ?? false
        // Migrate the old single-provider "aiModelID" preference if present.
        selectedModelID = defaults.string(forKey: "selectedModelID")
            ?? defaults.string(forKey: "aiModelID")
            ?? AIModelOption.default.id
        includeActiveFile = defaults.object(forKey: "includeActiveFile") as? Bool ?? true
        anthropicKey = Keychain.load(AIProvider.anthropic.keychainAccount) ?? ""
        openAIKey = Keychain.load(AIProvider.openai.keychainAccount) ?? ""
        googleKey = Keychain.load(AIProvider.google.keychainAccount) ?? ""
    }
}
