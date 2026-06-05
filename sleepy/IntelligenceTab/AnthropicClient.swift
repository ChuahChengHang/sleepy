//
//  AnthropicClient.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation

// Anthropic Messages API. The system prompt + file context are sent as cache-control blocks so
// repeated turns hit the prompt cache. Parses the SSE `content_block_delta` text deltas.
enum AnthropicClient {
    nonisolated static func stream(apiKey: String, request req: LLMRequest) -> AsyncThrowingStream<String, Error> {
        var systemBlocks: [[String: Any]] = [[
            "type": "text",
            "text": req.systemText,
            "cache_control": ["type": "ephemeral"],
        ]]
        if let context = req.fileContext {
            systemBlocks.append([
                "type": "text",
                "text": context,
                "cache_control": ["type": "ephemeral"],
            ])
        }

        let messages = req.messages.map { ["role": $0.role == .user ? "user" : "assistant", "content": $0.text] }
        let body: [String: Any] = [
            "model": req.model,
            "max_tokens": 2048,
            "system": systemBlocks,
            "messages": messages,
            "stream": true,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return AIService.failed(.encoding) }

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = data

        return AIService.run(request) { payload in
            guard let json = AIService.json(payload), let type = json["type"] as? String else { return .skip }
            switch type {
            case "content_block_delta":
                if let delta = json["delta"] as? [String: Any], let text = delta["text"] as? String { return .text(text) }
                return .skip
            case "error":
                let message = (json["error"] as? [String: Any])?["message"] as? String ?? "Streaming error"
                throw AIError.message(message)
            case "message_stop":
                return .done
            default:
                return .skip
            }
        }
    }
}
