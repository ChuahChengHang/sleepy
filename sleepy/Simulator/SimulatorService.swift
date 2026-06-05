//
//  SimulatorService.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI
import Observation

// One bootable iOS Simulator device reported by `simctl` (or a synthetic "My Mac" for macOS apps).
struct SimDevice: Identifiable, Hashable {
    let udid: String
    let name: String
    let isBooted: Bool
    let runtime: String // e.g. "iOS 18.0" or "macOS"
    var id: String { udid }
}

// The Xcode project/workspace found at the workspace root. We prefer a `.xcworkspace` over a bare
// `.xcodeproj` since that's what xcodebuild wants when one exists. `nonisolated` so the off-main
// tool queries can read it.
nonisolated struct XcodeProject: Equatable {
    let url: URL
    let isWorkspace: Bool
    var name: String { url.deletingPathExtension().lastPathComponent }
    var flag: (String, String) { (isWorkspace ? "-workspace" : "-project", url.lastPathComponent) }

    static func find(in folder: URL?) -> XcodeProject? {
        guard let folder,
              let entries = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return nil }
        if let workspace = entries.first(where: { $0.pathExtension == "xcworkspace" }) {
            return XcodeProject(url: workspace, isWorkspace: true)
        }
        if let project = entries.first(where: { $0.pathExtension == "xcodeproj" }) {
            return XcodeProject(url: project, isWorkspace: false)
        }
        return nil
    }
}

// A Swift Package (`Package.swift`) at the workspace root, with its executable products. Lets the
// build/run pipeline treat a SwiftPM package like an Xcode project — `swift build` + run the built
// binary — when there's no `.xcodeproj`. `nonisolated` so off-main tool queries can read it.
nonisolated struct SwiftPackage: Equatable {
    let root: URL
    let name: String
    let executables: [String]
}

// What the selected scheme runs on. macOS apps run on the Mac (like Xcode's "My Mac"); iOS apps run
// on a simulator.
nonisolated enum RunPlatform: Equatable { case macOS, iOSSimulator }

// Where the build/run currently is. Drives the in-app status pill and which controls show.
nonisolated enum BuildPhase: Equatable { case idle, building, launching, running, failed }

// A compiler diagnostic parsed out of xcodebuild output, surfaced in the Problems panel.
nonisolated struct BuildIssue: Identifiable {
    let id = UUID()
    let url: URL
    let line: Int     // 1-based, as xcodebuild reports it
    let column: Int   // 1-based
    let message: String
    let isError: Bool
}

// The Sendable result of the build step, handed back from the detached build task.
nonisolated struct BuildResult {
    let status: Int32
    let issues: [BuildIssue]
    let log: String
    let appURL: URL?
}

// A cancellable external process. `nonisolated` + `@unchecked Sendable` (guarded by a lock) so it
// runs off the main actor in the detached build task, while the @MainActor service can still hold
// it and `cancel()` it when the user taps Stop.
nonisolated final class ProcessRunner: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false

    @discardableResult
    func run(_ launchPath: String, _ arguments: [String], in directory: URL?) -> (status: Int32, output: String) {
        lock.lock()
        let alreadyCancelled = cancelled
        lock.unlock()
        if alreadyCancelled { return (15, "") }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        if let directory { process.currentDirectoryURL = directory }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        lock.lock()
        self.process = process
        lock.unlock()

        do {
            try process.run()
        } catch {
            return (1, error.localizedDescription)
        }
        // Drain before waiting so a large log can't deadlock the pipe buffer.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let process = self.process
        lock.unlock()
        process?.terminate()
    }
}

// Owns build/run state for the open Xcode project: detected project, schemes, target platform, and
// (for iOS) the available simulators. Build/Run drive xcodebuild directly (not the terminal) so the
// app shows an in-place status pill + Stop and routes compile errors into the Problems panel.
// Platform-aware, like Xcode: a macOS app builds for "My Mac" and launches on the Mac; an iOS app
// builds + installs + launches on the chosen simulator (booting Apple's Simulator.app).
@MainActor
@Observable
final class SimulatorService {
    private(set) var project: XcodeProject?
    // Set when the workspace root is a Swift package (no .xcodeproj) with an executable product.
    private(set) var package: SwiftPackage?
    private(set) var platform: RunPlatform = .iOSSimulator
    private(set) var devices: [SimDevice] = []
    private(set) var schemes: [String] = []
    private(set) var isPreparing = false

    private(set) var phase: BuildPhase = .idle
    private(set) var issues: [BuildIssue] = []
    private(set) var lastBuildLog = ""

    var selectedDeviceUDID: String?
    var selectedScheme: String?

    private var folderURL: URL?
    @ObservationIgnored private var runner: ProcessRunner?
    @ObservationIgnored private var runningBundleID: String?

    var isAvailable: Bool { (project != nil || package != nil) && Self.hasXcrun }
    var isPackage: Bool { package != nil }
    var selectedDevice: SimDevice? { devices.first { $0.udid == selectedDeviceUDID } }

    var isBusy: Bool { phase == .building || phase == .launching }
    var isActive: Bool { isBusy || phase == .running }
    var canRun: Bool { isAvailable && selectedDevice != nil && (selectedScheme != nil) && !isPreparing && !isActive }
    var errorCount: Int { issues.filter(\.isError).count }
    // iOS project but no simulator runtimes are installed — prompt the user to download one.
    var needsSimulatorDownload: Bool { isAvailable && platform == .iOSSimulator && !isPreparing && devices.isEmpty }

    private static let hasXcrun = FileManager.default.fileExists(atPath: "/usr/bin/xcrun")

    func setWorkspace(_ url: URL?) {
        guard url != folderURL else { return }
        // Leaving a project: cancel any in-flight build so its (possibly failed) result can't land
        // on the new workspace and lock everything up.
        runner?.cancel()
        runner = nil
        runningBundleID = nil
        folderURL = url
        project = XcodeProject.find(in: url)
        package = nil
        schemes = []
        selectedScheme = nil
        devices = []
        selectedDeviceUDID = nil
        phase = .idle
        issues = []
        // Reload for an Xcode project, or a Swift package manifest (its products are read off-main).
        guard Self.hasXcrun, project != nil || Self.hasPackageManifest(url) else { return }
        reload()
    }

    // (Re)load schemes/products, detect the target platform, then load devices — all off the main
    // actor. Dispatches to the Xcode-project path or the Swift-package path.
    func reload() {
        guard let folderURL else { return }
        if let project {
            reloadXcode(project: project, folder: folderURL)
        } else if Self.hasPackageManifest(folderURL) {
            reloadPackage(folder: folderURL)
        }
    }

    private func reloadXcode(project: XcodeProject, folder folderURL: URL) {
        isPreparing = true
        Task {
            let schemes = await Task.detached { Self.loadSchemes(project: project, in: folderURL) }.value
            self.schemes = schemes
            if selectedScheme == nil || !schemes.contains(selectedScheme!) { selectedScheme = schemes.first }
            let scheme = selectedScheme
            let platform = await Task.detached { Self.detectPlatform(project: project, scheme: scheme, in: folderURL) }.value
            self.platform = platform
            let devices = await Task.detached { Self.loadDevices(platform: platform) }.value
            self.devices = devices
            if selectedDeviceUDID == nil || !devices.contains(where: { $0.udid == selectedDeviceUDID }) {
                selectedDeviceUDID = devices.first(where: { $0.isBooted })?.udid ?? devices.first?.udid
            }
            isPreparing = false
        }
    }

    // A Swift package builds for the Mac. We only drive the in-app pipeline when it has an executable
    // product to run (a pure library has nothing to launch/mirror — that's left to per-file Build).
    private func reloadPackage(folder folderURL: URL) {
        isPreparing = true
        Task {
            let pkg = await Task.detached { Self.findPackage(in: folderURL) }.value
            if let pkg, !pkg.executables.isEmpty {
                self.package = pkg
                self.platform = .macOS
                self.schemes = pkg.executables
                if selectedScheme == nil || !pkg.executables.contains(selectedScheme!) { selectedScheme = pkg.executables.first }
                self.devices = [SimDevice(udid: "macos", name: "My Mac", isBooted: true, runtime: "macOS")]
                self.selectedDeviceUDID = "macos"
            } else {
                self.package = nil
            }
            isPreparing = false
        }
    }

    // MARK: - Build & Run

    func run(lsp: LanguageService) { start(launch: true, lsp: lsp) }
    func build(lsp: LanguageService) { start(launch: false, lsp: lsp) }

    func stop() {
        runner?.cancel()
        runner = nil
        if phase == .running, platform == .iOSSimulator, let udid = selectedDeviceUDID, let bundle = runningBundleID, let folderURL {
            Task.detached { _ = Self.run("/usr/bin/xcrun", ["simctl", "terminate", udid, bundle], in: folderURL) }
        }
        phase = .idle
    }

    private func start(launch: Bool, lsp: LanguageService) {
        guard let scheme = selectedScheme, let device = selectedDevice, let folderURL, !isActive,
              project != nil || package != nil else { return }
        phase = .building
        issues = []
        runningBundleID = nil
        lsp.clearBuildDiagnostics()

        let runner = ProcessRunner()
        self.runner = runner
        let buildFolder = folderURL
        let platform = self.platform
        let udid = device.udid
        let xcodeProject = self.project
        Task {
            let result = await Task.detached {
                if let xcodeProject {
                    Self.performBuild(runner: runner, project: xcodeProject, scheme: scheme, folder: buildFolder, platform: platform)
                } else {
                    Self.performPackageBuild(runner: runner, product: scheme, folder: buildFolder)
                }
            }.value
            // Drop the result if the user left this workspace / started another build.
            guard self.runner === runner, self.folderURL == buildFolder else { return }
            lastBuildLog = result.log
            issues = result.issues
            lsp.setBuildDiagnostics(grouped(result.issues))

            guard result.status == 0 else { self.runner = nil; phase = .failed; return }
            guard launch else { self.runner = nil; phase = .idle; return }
            guard let app = result.appURL else { self.runner = nil; phase = .failed; return }

            phase = .launching
            switch platform {
            case .iOSSimulator:
                let outcome = await Task.detached { Self.launchOniOS(runner: runner, app: app, udid: udid, folder: buildFolder) }.value
                guard self.runner === runner, self.folderURL == buildFolder else { return }
                self.runner = nil
                runningBundleID = outcome.bundleID
                phase = outcome.launched ? .running : .failed
            case .macOS:
                runningBundleID = Self.bundleIdentifier(at: app)
                phase = .running
                // Runs the Mac app's binary until it quits or Stop cancels the runner (like Xcode).
                _ = await Task.detached { Self.launchOnMac(runner: runner, app: app, folder: buildFolder) }.value
                guard self.runner === runner, self.folderURL == buildFolder else { return }
                self.runner = nil
                phase = .idle
            }
        }
    }

    // Download an iOS simulator runtime when none are installed (xcodebuild handles the download).
    func downloadSimulator(in terminal: TerminalSession) {
        terminal.run("xcodebuild -downloadPlatform iOS")
    }

    // Map parsed build issues to LSP-style diagnostics keyed by file, for the Problems panel.
    private func grouped(_ issues: [BuildIssue]) -> [URL: [LSPDiagnostic]] {
        var map: [URL: [LSPDiagnostic]] = [:]
        for issue in issues {
            let line = max(0, issue.line - 1)
            let character = max(0, issue.column - 1)
            let diagnostic = LSPDiagnostic(
                line: line,
                character: character,
                endLine: line,
                endCharacter: character,
                severity: issue.isError ? .error : .warning,
                message: issue.message
            )
            map[issue.url, default: []].append(diagnostic)
        }
        return map
    }

    // MARK: - Build pipeline (off-main)

    // Build the scheme for the target platform, then locate the produced `.app`. We deliberately do
    // NOT pass `-derivedDataPath`: building into Xcode's *default* DerivedData means the build feeds
    // the very same `build_root` that `buildServer.json` (and therefore sourcekit-lsp) reads, so a
    // ⌘B refreshes cross-file symbol resolution instead of every sibling type reading "cannot find …
    // in scope." The product location is resolved from build settings rather than a hardcoded
    // subpath. Returns the status, parsed diagnostics, log, and app URL.
    nonisolated private static func performBuild(runner: ProcessRunner, project: XcodeProject, scheme: String, folder: URL, platform: RunPlatform) -> BuildResult {
        let (flag, file) = project.flag
        // Build device-agnostically for the simulator SDK; the specific device is only needed when
        // installing/launching. macOS builds straight for the Mac.
        let destination = platform == .macOS ? "platform=macOS" : "generic/platform=iOS Simulator"

        // Where the product will land (in the default DerivedData), read before building.
        let appURL = productURL(project: project, scheme: scheme, destination: destination, folder: folder)

        let build = runner.run("/usr/bin/xcrun", [
            "xcodebuild", flag, file,
            "-scheme", scheme,
            "-configuration", "Debug",
            "-destination", destination,
            "build",
        ], in: folder)
        let issues = parseIssues(build.output, relativeTo: folder)

        guard build.status == 0 else {
            return BuildResult(status: build.status, issues: issues, log: build.output, appURL: nil)
        }
        return BuildResult(status: 0, issues: issues, log: build.output, appURL: appURL)
    }

    // Resolve the built product's path from `xcodebuild -showBuildSettings` for this destination:
    // TARGET_BUILD_DIR/FULL_PRODUCT_NAME. Honors the default DerivedData, so it lines up with the
    // build above and with what sourcekit-lsp sees.
    nonisolated private static func productURL(project: XcodeProject, scheme: String, destination: String, folder: URL) -> URL? {
        let (flag, file) = project.flag
        let result = run("/usr/bin/xcrun", [
            "xcodebuild", "-showBuildSettings", "-json",
            "-configuration", "Debug", flag, file, "-scheme", scheme,
            "-destination", destination,
        ], in: folder)
        guard let data = result.stdout.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let settings = array.first?["buildSettings"] as? [String: Any],
              let dir = settings["TARGET_BUILD_DIR"] as? String,
              let name = settings["FULL_PRODUCT_NAME"] as? String else { return nil }
        return URL(fileURLWithPath: dir).appendingPathComponent(name)
    }

    // Build a Swift package's executable product with `swift build`, then locate the produced binary
    // via `--show-bin-path`. swiftc emits the same `path:line:col: error|warning:` format, so the
    // existing parser feeds the Problems panel. The "app" handed back is the bare binary.
    nonisolated private static func performPackageBuild(runner: ProcessRunner, product: String, folder: URL) -> BuildResult {
        let build = runner.run("/usr/bin/xcrun", ["swift", "build", "--product", product], in: folder)
        let issues = parseIssues(build.output, relativeTo: folder)
        guard build.status == 0 else {
            return BuildResult(status: build.status, issues: issues, log: build.output, appURL: nil)
        }
        let binPath = run("/usr/bin/xcrun", ["swift", "build", "--product", product, "--show-bin-path"], in: folder)
            .stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let binary = URL(fileURLWithPath: binPath).appendingPathComponent(product)
        let appURL = FileManager.default.isExecutableFile(atPath: binary.path) ? binary : nil
        return BuildResult(status: 0, issues: issues, log: build.output, appURL: appURL)
    }

    // Boot the simulator, install, and launch the app; returns whether it launched + the bundle id.
    nonisolated private static func launchOniOS(runner: ProcessRunner, app: URL, udid: String, folder: URL) -> (launched: Bool, bundleID: String?) {
        guard let bundleID = bundleIdentifier(at: app) else { return (false, nil) }
        _ = runner.run("/usr/bin/xcrun", ["simctl", "boot", udid], in: folder) // ok to fail if booted
        _ = runner.run("/usr/bin/open", ["-a", "Simulator"], in: folder)
        let install = runner.run("/usr/bin/xcrun", ["simctl", "install", udid, app.path], in: folder)
        guard install.status == 0 else { return (false, bundleID) }
        let launch = runner.run("/usr/bin/xcrun", ["simctl", "launch", udid, bundleID], in: folder)
        return (launch.status == 0, bundleID)
    }

    // Run the Mac app directly so Stop (runner.cancel) terminates it. Blocks until exit. `app` is a
    // `.app` bundle (Xcode) or a bare executable (Swift package product).
    nonisolated private static func launchOnMac(runner: ProcessRunner, app: URL, folder: URL) -> Int32 {
        let binary = app.pathExtension == "app" ? executable(in: app) : app
        guard let binary, FileManager.default.isExecutableFile(atPath: binary.path) else { return 1 }
        return runner.run(binary.path, [], in: folder).status
    }

    // Info.plist sits at the bundle root for iOS apps and under Contents/ for macOS apps.
    nonisolated private static func bundleIdentifier(at app: URL) -> String? {
        for plist in [app.appendingPathComponent("Info.plist"), app.appendingPathComponent("Contents/Info.plist")] {
            if let data = try? Data(contentsOf: plist),
               let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
               let info = object as? [String: Any],
               let identifier = info["CFBundleIdentifier"] as? String {
                return identifier
            }
        }
        return nil
    }

    nonisolated private static func executable(in app: URL) -> URL? {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let info = object as? [String: Any],
              let name = info["CFBundleExecutable"] as? String else { return nil }
        return app.appendingPathComponent("Contents/MacOS/\(name)")
    }

    // Pull `path:line:col: error|warning: message` lines out of the build log, deduped.
    nonisolated private static func parseIssues(_ log: String, relativeTo folder: URL) -> [BuildIssue] {
        guard let regex = try? NSRegularExpression(pattern: #"^(.+?):(\d+):(\d+): (error|warning): (.+)$"#, options: [.anchorsMatchLines]) else { return [] }
        let text = log as NSString
        var seen = Set<String>()
        var result: [BuildIssue] = []
        for match in regex.matches(in: log, range: NSRange(location: 0, length: text.length)) {
            let path = text.substring(with: match.range(at: 1))
            guard let line = Int(text.substring(with: match.range(at: 2))),
                  let column = Int(text.substring(with: match.range(at: 3))) else { continue }
            let isError = text.substring(with: match.range(at: 4)) == "error"
            let message = text.substring(with: match.range(at: 5))
            let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : folder.appendingPathComponent(path)
            let key = "\(url.path):\(line):\(column):\(message)"
            if seen.insert(key).inserted {
                result.append(BuildIssue(url: url, line: line, column: column, message: message, isError: isError))
            }
        }
        return result
    }

    // MARK: - Tool queries (off-main)

    // A `Package.swift` sits at the workspace root.
    nonisolated private static func hasPackageManifest(_ url: URL?) -> Bool {
        guard let url else { return false }
        return FileManager.default.fileExists(atPath: url.appendingPathComponent("Package.swift").path)
    }

    // Read a Swift package's name + executable products via `swift package dump-package` (JSON). An
    // executable product has an "executable" key in its `type`; we also fall back to executable
    // targets for the common single-target package.
    nonisolated private static func findPackage(in folder: URL?) -> SwiftPackage? {
        guard let folder, hasPackageManifest(folder) else { return nil }
        let result = run("/usr/bin/xcrun", ["swift", "package", "dump-package"], in: folder)
        guard let data = result.stdout.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return SwiftPackage(root: folder, name: folder.lastPathComponent, executables: [])
        }
        let name = (root["name"] as? String) ?? folder.lastPathComponent
        var executables: [String] = []
        for product in (root["products"] as? [[String: Any]]) ?? [] {
            if let type = product["type"] as? [String: Any], type.keys.contains("executable"),
               let productName = product["name"] as? String {
                executables.append(productName)
            }
        }
        if executables.isEmpty {
            for target in (root["targets"] as? [[String: Any]]) ?? [] where (target["type"] as? String) == "executable" {
                if let targetName = target["name"] as? String { executables.append(targetName) }
            }
        }
        return SwiftPackage(root: folder, name: name, executables: executables)
    }

    nonisolated private static func loadSchemes(project: XcodeProject, in folder: URL) -> [String] {
        let (flag, file) = project.flag
        let result = run("/usr/bin/xcrun", ["xcodebuild", "-list", "-json", flag, file], in: folder)
        guard let data = result.stdout.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let container = (root["workspace"] as? [String: Any]) ?? (root["project"] as? [String: Any])
        return (container?["schemes"] as? [String]) ?? []
    }

    // Read the scheme's SUPPORTED_PLATFORMS / SDKROOT to decide macOS vs iOS.
    nonisolated private static func detectPlatform(project: XcodeProject, scheme: String?, in folder: URL) -> RunPlatform {
        guard let scheme else { return .iOSSimulator }
        let (flag, file) = project.flag
        let result = run("/usr/bin/xcrun", ["xcodebuild", "-showBuildSettings", "-json", "-configuration", "Debug", flag, file, "-scheme", scheme], in: folder)
        guard let data = result.stdout.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let settings = array.first?["buildSettings"] as? [String: Any] else { return .iOSSimulator }
        let supported = (settings["SUPPORTED_PLATFORMS"] as? String) ?? ""
        let sdkroot = (settings["SDKROOT"] as? String) ?? ""
        if supported.contains("iphone") || sdkroot.contains("iphone") { return .iOSSimulator }
        if supported.contains("macosx") || sdkroot.contains("macosx") { return .macOS }
        return .iOSSimulator
    }

    nonisolated private static func loadDevices(platform: RunPlatform) -> [SimDevice] {
        switch platform {
        case .macOS:
            return [SimDevice(udid: "macos", name: "My Mac", isBooted: true, runtime: "macOS")]
        case .iOSSimulator:
            return loadSimulatorDevices()
        }
    }

    nonisolated private static func loadSimulatorDevices() -> [SimDevice] {
        let result = run("/usr/bin/xcrun", ["simctl", "list", "devices", "available", "--json"], in: nil)
        guard let data = result.stdout.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let byRuntime = root["devices"] as? [String: [[String: Any]]] else { return [] }

        var devices: [SimDevice] = []
        for (runtimeKey, list) in byRuntime where runtimeKey.contains("iOS") {
            let runtime = prettyRuntime(runtimeKey)
            for entry in list {
                guard let udid = entry["udid"] as? String, let name = entry["name"] as? String else { continue }
                let booted = (entry["state"] as? String) == "Booted"
                devices.append(SimDevice(udid: udid, name: name, isBooted: booted, runtime: runtime))
            }
        }
        // Booted first, then newest runtime, then name.
        return devices.sorted {
            if $0.isBooted != $1.isBooted { return $0.isBooted }
            if $0.runtime != $1.runtime { return $0.runtime > $1.runtime }
            return $0.name < $1.name
        }
    }

    // "com.apple.CoreSimulator.SimRuntime.iOS-18-0" -> "iOS 18.0"
    nonisolated private static func prettyRuntime(_ key: String) -> String {
        guard let tail = key.split(separator: ".").last else { return key }
        return tail.replacingOccurrences(of: "-", with: ".").replacingOccurrences(of: "iOS.", with: "iOS ")
    }

    nonisolated private static func run(_ launchPath: String, _ arguments: [String], in directory: URL?) -> (status: Int32, stdout: String, stderr: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        if let directory { process.currentDirectoryURL = directory }

        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err

        do {
            try process.run()
        } catch {
            return (1, "", error.localizedDescription)
        }
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus,
                String(data: outData, encoding: .utf8) ?? "",
                String(data: errData, encoding: .utf8) ?? "")
    }
}
