//
//  LSPClient.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation
import Observation

// A minimal Language Server Protocol client: spawns a server, speaks Content-Length framed
// JSON-RPC over stdio, and surfaces `publishDiagnostics`. Kept out of the views (per
// CONTRIBUTING) — LanguageService drives it. All state stays on the main actor; stdout is read
// on a background handler that hops back here with the bytes.
@MainActor
@Observable
final class LSPClient {
    private(set) var isRunning = false

    var onDiagnostics: ((URL, [LSPDiagnostic]) -> Void)?

    private var process: Process?
    private var stdin: FileHandle?
    private var inbox = Data()
    private var versions: [String: Int] = [:]
    private var queuedOpens: [() -> Void] = []
    private let initializeID = 1

    // Outstanding client→server requests (hover, definition, …) keyed by id, resolved when the
    // matching response arrives.
    private var pendingRequests: [Int: (Any?) -> Void] = [:]
    private var nextRequestID = 100

    // MARK: - Lifecycle

    func start(launchPath: String, arguments: [String], rootURL: URL) {
        guard process == nil else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        // A launchd GUI app has a stripped PATH, so a server can't find its sibling toolchain
        // (gopls→go, typescript-language-server→node, …). Prepend the usual install dirs.
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extra = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin",
                     "\(home)/.cargo/bin", "\(home)/.local/bin", "\(home)/go/bin"].joined(separator: ":")
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = environment["PATH"].map { "\(extra):\($0)" } ?? extra
        process.environment = environment
        // Run from the project root so sourcekit-lsp (and the build server it spawns) resolve
        // buildServer.json / Package.swift relative to it, like running the server in the project dir.
        process.currentDirectoryURL = rootURL

        let inPipe = Pipe()
        let outPipe = Pipe()
        process.standardInput = inPipe
        process.standardOutput = outPipe
        // Discard server logs. Must be /dev/null, not an unread Pipe — a chatty server (rust-analyzer,
        // gopls, clangd, …) would fill the pipe buffer and block on its stderr write, stalling.
        process.standardError = FileHandle.nullDevice

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            Task { @MainActor in self.receive(data) }
        }

        do {
            try process.run()
        } catch {
            print("Couldn't launch language server: \(error)")
            return
        }

        self.process = process
        self.stdin = inPipe.fileHandleForWriting

        let params: [String: Any] = [
            "processId": Int(ProcessInfo.processInfo.processIdentifier),
            "rootUri": rootURL.absoluteString,
            // Some servers prefer workspaceFolders over the (deprecated) rootUri for project detection.
            "workspaceFolders": [["uri": rootURL.absoluteString, "name": rootURL.lastPathComponent]],
            "capabilities": [
                "textDocument": [
                    "publishDiagnostics": ["relatedInformation": true],
                    "synchronization": ["didSave": true, "dynamicRegistration": false],
                    "definition": ["dynamicRegistration": false, "linkSupport": true],
                ],
            ],
        ]
        send(["jsonrpc": "2.0", "id": initializeID, "method": "initialize", "params": params])
    }

    func stop() {
        process?.terminate()
        process = nil
        stdin = nil
        isRunning = false
        inbox.removeAll()
        versions.removeAll()
        queuedOpens.removeAll()
        pendingRequests.values.forEach { $0(nil) }
        pendingRequests.removeAll()
    }

    // MARK: - Requests

    // Ask the server to resolve the definition at a position; replies with the first location
    // (file + 0-based line) or nil. Reuses our jump-to-line machinery once the URL is opened.
    func definition(uri: String, line: Int, character: Int, completion: @escaping ((url: URL, line: Int)?) -> Void) {
        request("textDocument/definition", [
            "textDocument": ["uri": uri],
            "position": ["line": line, "character": character],
        ]) { result in
            completion(Self.location(from: result))
        }
    }

    private func request(_ method: String, _ params: [String: Any], completion: @escaping (Any?) -> Void) {
        guard isRunning else { completion(nil); return }
        let id = nextRequestID
        nextRequestID += 1
        pendingRequests[id] = completion
        send(["jsonrpc": "2.0", "id": id, "method": method, "params": params])
    }

    // Pull the first usable (uri, line) out of a definition response, which the spec allows to be
    // a single Location, an array of Locations, or an array of LocationLinks.
    private static func location(from result: Any?) -> (url: URL, line: Int)? {
        func parse(_ entry: [String: Any]) -> (url: URL, line: Int)? {
            if let uri = entry["uri"] as? String, let url = URL(string: uri),
               let range = entry["range"] as? [String: Any], let start = range["start"] as? [String: Any] {
                return (url, start["line"] as? Int ?? 0)
            }
            if let uri = entry["targetUri"] as? String, let url = URL(string: uri) {
                let range = (entry["targetSelectionRange"] as? [String: Any]) ?? (entry["targetRange"] as? [String: Any])
                let start = range?["start"] as? [String: Any]
                return (url, start?["line"] as? Int ?? 0)
            }
            return nil
        }
        if let entry = result as? [String: Any] { return parse(entry) }
        if let array = result as? [[String: Any]], let first = array.first { return parse(first) }
        return nil
    }

    // MARK: - Document sync

    func didOpen(uri: String, languageId: String, text: String) {
        let work = { [weak self] in
            self?.versions[uri] = 1
            self?.notify("textDocument/didOpen", [
                "textDocument": ["uri": uri, "languageId": languageId, "version": 1, "text": text],
            ])
        }
        if isRunning { work() }else { queuedOpens.append(work) }
    }

    func didChange(uri: String, text: String) {
        guard isRunning else { return }
        let version = (versions[uri] ?? 1) + 1
        versions[uri] = version
        notify("textDocument/didChange", [
            "textDocument": ["uri": uri, "version": version],
            "contentChanges": [["text": text]],
        ])
    }

    func didClose(uri: String) {
        guard isRunning else { return }
        versions[uri] = nil
        notify("textDocument/didClose", ["textDocument": ["uri": uri]])
    }

    // MARK: - JSON-RPC plumbing

    private func notify(_ method: String, _ params: [String: Any]) {
        send(["jsonrpc": "2.0", "method": method, "params": params])
    }

    private func send(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return }
        var message = Data("Content-Length: \(data.count)\r\n\r\n".utf8)
        message.append(data)
        try? stdin?.write(contentsOf: message)
    }

    private func receive(_ data: Data) {
        inbox.append(data)
        let separator = Data("\r\n\r\n".utf8)

        while let headerRange = inbox.firstRange(of: separator) {
            let headerData = inbox.subdata(in: inbox.startIndex..<headerRange.lowerBound)
            let header = String(data: headerData, encoding: .utf8) ?? ""
            guard let length = contentLength(in: header) else {
                inbox.removeSubrange(inbox.startIndex..<headerRange.upperBound)
                continue
            }
            let bodyStart = headerRange.upperBound
            guard inbox.distance(from: bodyStart, to: inbox.endIndex) >= length else { return } // wait for more bytes.

            let bodyEnd = inbox.index(bodyStart, offsetBy: length)
            let body = inbox.subdata(in: bodyStart..<bodyEnd)
            inbox.removeSubrange(inbox.startIndex..<bodyEnd)

            if let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                handle(json)
            }
        }
    }

    private func contentLength(in header: String) -> Int? {
        for line in header.split(separator: "\r\n") where line.lowercased().hasPrefix("content-length:") {
            return Int(line.split(separator: ":")[1].trimmingCharacters(in: .whitespaces))
        }
        return nil
    }

    private func handle(_ json: [String: Any]) {
        if let method = json["method"] as? String {
            if method == "textDocument/publishDiagnostics", let params = json["params"] as? [String: Any] {
                handleDiagnostics(params)
            }
            // Answer any server→client request so the server doesn't stall waiting on us.
            if let id = json["id"] {
                send(["jsonrpc": "2.0", "id": id, "result": NSNull()])
            }
        } else if let id = json["id"] as? Int, id == initializeID {
            isRunning = true
            notify("initialized", [:])
            queuedOpens.forEach { $0() }
            queuedOpens.removeAll()
        } else if let id = json["id"] as? Int, let handler = pendingRequests.removeValue(forKey: id) {
            // A response to one of our requests (hover, definition, …).
            let result = json["result"]
            handler(result is NSNull ? nil : result)
        }
    }

    private func handleDiagnostics(_ params: [String: Any]) {
        guard let uri = params["uri"] as? String, let url = URL(string: uri) else { return }
        let raw = params["diagnostics"] as? [[String: Any]] ?? []

        let diagnostics: [LSPDiagnostic] = raw.compactMap { entry in
            guard let range = entry["range"] as? [String: Any],
                  let start = range["start"] as? [String: Any],
                  let end = range["end"] as? [String: Any],
                  let message = entry["message"] as? String else { return nil }
            let severity = LSPDiagnostic.Severity(rawValue: entry["severity"] as? Int ?? 1) ?? .error
            return LSPDiagnostic(
                line: start["line"] as? Int ?? 0,
                character: start["character"] as? Int ?? 0,
                endLine: end["line"] as? Int ?? 0,
                endCharacter: end["character"] as? Int ?? 0,
                severity: severity,
                message: message
            )
        }
        onDiagnostics?(url, diagnostics)
    }
}
