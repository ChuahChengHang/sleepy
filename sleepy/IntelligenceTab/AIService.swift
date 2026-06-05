//
//  AIService.swift
//  sleepy
//
//  Provider-agnostic streaming chat. The UI builds a neutral `LLMRequest`; this routes it to the
//  right provider, which translates it to that vendor's wire format and parses its server-sent
//  events back into plain text deltas. A shared `run` drives the HTTP/SSE plumbing so each provider
//  only has to build its request and parse one `data:` payload.
//

import Foundation

// One turn of the conversation, vendor-neutral.
nonisolated struct LLMMessage {
    enum Role { case user, assistant }
    let role: Role
    let text: String
}

// A complete request the assistant wants to make, before any provider-specific shaping.
nonisolated struct LLMRequest {
    let model: String          // exact API model id
    let systemText: String     // base system prompt
    let fileContext: String?   // formatted "open files" context, or nil
    let messages: [LLMMessage]
}

nonisolated enum AIError: LocalizedError {
    case api(status: Int, detail: String)
    case message(String)
    case encoding

    var errorDescription: String? {
        switch self {
        case let .api(status, detail): "API error \(status): \(detail.prefix(300))"
        case let .message(message): message
        case .encoding: "Could not encode the request."
        }
    }
}

// The outcome of parsing a single SSE `data:` payload.
nonisolated enum SSEEvent { case text(String), skip, done }

enum AIService {
    nonisolated static func stream(provider: AIProvider, apiKey: String, request: LLMRequest) -> AsyncThrowingStream<String, Error> {
        switch provider {
        case .anthropic: AnthropicClient.stream(apiKey: apiKey, request: request)
        case .openai: OpenAIClient.stream(apiKey: apiKey, request: request)
        case .google: GoogleClient.stream(apiKey: apiKey, request: request)
        }
    }

    // Shared SSE driver: POST, surface a non-200 as `AIError.api`, then feed every `data:` line to
    // `parse`, yielding its text until `.done` or the stream ends. Cancellable via the consumer.
    nonisolated static func run(_ request: URLRequest, parse: @escaping @Sendable (String) throws -> SSEEvent) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                        var data = Data()
                        for try await byte in bytes { data.append(byte) }
                        throw AIError.api(status: http.statusCode, detail: String(data: data, encoding: .utf8) ?? "")
                    }
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:") else { continue }
                        let payload = String(line.dropFirst("data:".count)).trimmingCharacters(in: .whitespaces)
                        if payload.isEmpty { continue }
                        switch try parse(payload) {
                        case let .text(text): continuation.yield(text)
                        case .skip: continue
                        case .done: continuation.finish(); return
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // A stream that fails immediately — used when a request can't even be encoded.
    nonisolated static func failed(_ error: AIError) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: error) }
    }

    nonisolated static func json(_ payload: String) -> [String: Any]? {
        guard let data = payload.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}

// MARK: - OpenAI (chat/completions)

enum OpenAIClient {
    nonisolated static func stream(apiKey: String, request req: LLMRequest) -> AsyncThrowingStream<String, Error> {
        var system = req.systemText
        if let context = req.fileContext { system += "\n\n" + context }

        var messages: [[String: Any]] = [["role": "system", "content": system]]
        messages += req.messages.map { ["role": $0.role == .user ? "user" : "assistant", "content": $0.text] }

        let body: [String: Any] = ["model": req.model, "messages": messages, "stream": true]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return AIService.failed(.encoding) }

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = data

        return AIService.run(request) { payload in
            if payload == "[DONE]" { return .done }
            guard let json = AIService.json(payload) else { return .skip }
            if let error = json["error"] as? [String: Any] {
                throw AIError.message(error["message"] as? String ?? "OpenAI streaming error")
            }
            guard let choices = json["choices"] as? [[String: Any]],
                  let delta = choices.first?["delta"] as? [String: Any],
                  let text = delta["content"] as? String else { return .skip }
            return .text(text)
        }
    }
}

// MARK: - Google (Gemini streamGenerateContent)

enum GoogleClient {
    nonisolated static func stream(apiKey: String, request req: LLMRequest) -> AsyncThrowingStream<String, Error> {
        var system = req.systemText
        if let context = req.fileContext { system += "\n\n" + context }

        // Gemini roles are "user" / "model"; the system prompt rides in `system_instruction`.
        let contents = req.messages.map { message in
            ["role": message.role == .user ? "user" : "model", "parts": [["text": message.text]]] as [String: Any]
        }
        let body: [String: Any] = [
            "system_instruction": ["parts": [["text": system]]],
            "contents": contents,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return AIService.failed(.encoding) }

        // Key goes in a header (not the URL query) so it stays out of logs.
        let endpoint = "https://generativelanguage.googleapis.com/v1beta/models/\(req.model):streamGenerateContent?alt=sse"
        guard let url = URL(string: endpoint) else { return AIService.failed(.message("Invalid model id")) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = data

        return AIService.run(request) { payload in
            guard let json = AIService.json(payload) else { return .skip }
            if let error = json["error"] as? [String: Any] {
                throw AIError.message(error["message"] as? String ?? "Gemini streaming error")
            }
            guard let candidates = json["candidates"] as? [[String: Any]],
                  let content = candidates.first?["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]] else { return .skip }
            let text = parts.compactMap { $0["text"] as? String }.joined()
            return text.isEmpty ? .skip : .text(text)
        }
    }
}
