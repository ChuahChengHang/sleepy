//
//  AIProvider.swift
//  sleepy
//
//  The assistant can talk to several model providers. Each provider has its own endpoint, auth
//  scheme, and API key (kept separately in the keychain). `nonisolated` value types so they can be
//  read when building a request off the main actor.
//

import Foundation

// A model vendor. Adding one means: a case here, a branch in `AIService`, a key field in Settings,
// and entries in `AIModelOption.all`.
nonisolated enum AIProvider: String, CaseIterable, Identifiable {
    case anthropic, openai, google

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .anthropic: "Anthropic"
        case .openai: "OpenAI"
        case .google: "Google"
        }
    }

    // Keychain account for this provider's API key.
    var keychainAccount: String {
        switch self {
        case .anthropic: "anthropicAPIKey"
        case .openai: "openAIAPIKey"
        case .google: "googleAPIKey"
        }
    }

    var keyFieldLabel: String { "\(displayName) API Key" }

    // Where the user creates a key.
    var consoleURL: URL {
        switch self {
        case .anthropic: URL(string: "https://console.anthropic.com/settings/keys")!
        case .openai: URL(string: "https://platform.openai.com/api-keys")!
        case .google: URL(string: "https://aistudio.google.com/app/apikey")!
        }
    }
}

// A selectable model: the API model id, a friendly name, and which provider serves it. The catalog
// below is intentionally easy to edit as vendors ship new models.
nonisolated struct AIModelOption: Identifiable, Hashable {
    let id: String          // the exact API model id sent on the wire
    let displayName: String
    let provider: AIProvider

    static let all: [AIModelOption] = [
        // Anthropic
        .init(id: "claude-opus-4-8", displayName: "Claude Opus 4.8", provider: .anthropic),
        .init(id: "claude-sonnet-4-6", displayName: "Claude Sonnet 4.6", provider: .anthropic),
        .init(id: "claude-haiku-4-5-20251001", displayName: "Claude Haiku 4.5", provider: .anthropic),
        // OpenAI
        .init(id: "gpt-4o", displayName: "GPT-4o", provider: .openai),
        .init(id: "gpt-4o-mini", displayName: "GPT-4o mini", provider: .openai),
        .init(id: "gpt-4.1", displayName: "GPT-4.1", provider: .openai),
        // Google
        .init(id: "gemini-2.5-pro", displayName: "Gemini 2.5 Pro", provider: .google),
        .init(id: "gemini-2.0-flash", displayName: "Gemini 2.0 Flash", provider: .google),
    ]

    static let `default` = all.first { $0.id == "claude-sonnet-4-6" } ?? all[0]

    static func option(id: String) -> AIModelOption? { all.first { $0.id == id } }

    static func models(for provider: AIProvider) -> [AIModelOption] {
        all.filter { $0.provider == provider }
    }
}
