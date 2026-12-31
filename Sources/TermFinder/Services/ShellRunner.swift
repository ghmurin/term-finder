import Foundation

final class ShellRunner {
    private var cachedEnvironment: [String: String]?
    private var runningProcesses: [UUID: Process] = [:]
    private let lock = NSLock()

    func preloadEnvironment() {
        Task.detached(priority: .utility) { [weak self] in
            let env = Self.probeLoginShellEnvironment()
            self?.lock.lock()
            self?.cachedEnvironment = env
            self?.lock.unlock()
        }
    }

    func cancel(blockID: UUID) {
        lock.lock()
        let proc = runningProcesses[blockID]
        lock.unlock()
        if let proc, proc.isRunning {
            proc.terminate()
        }
    }

    func run(
        blockID: UUID,
        command: String,
        cwd: URL,
        selectedFiles: [FileItem],
        onChunk: @escaping (String) -> Void,
        onComplete: @escaping (Int32, Int) -> Void
    ) {
        Task.detached(priority: .userInitiated) { [weak self] in
            let start = Date()
            let shellPath = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"

            var env = self?.getEnvironment() ?? ProcessInfo.processInfo.environment
            env["TERM"] = "dumb"
            env["CLICOLOR"] = "0"
            if let first = selectedFiles.first {
                env["FILE"] = first.name
                env["FILE_PATH"] = first.url.path
            }
            if !selectedFiles.isEmpty {
                env["FILES"] = selectedFiles.map { ShellQuote.escape($0.name) }.joined(separator: " ")
            }

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: shellPath)
            proc.arguments = ["-c", command]
            proc.currentDirectoryURL = cwd
            proc.environment = env

            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = pipe

            let readHandle = pipe.fileHandleForReading
            readHandle.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    return
                }
                if let str = String(data: data, encoding: .utf8), !str.isEmpty {
                    DispatchQueue.main.async {
                        onChunk(str)
                    }
                }
            }

            self?.lock.lock()
            self?.runningProcesses[blockID] = proc
            self?.lock.unlock()

            do {
                try proc.run()
                proc.waitUntilExit()
            } catch {
                DispatchQueue.main.async {
                    onChunk("启动失败：\(error.localizedDescription)\n")
                }
            }

            readHandle.readabilityHandler = nil
            let remaining = readHandle.readDataToEndOfFile()
            if !remaining.isEmpty, let str = String(data: remaining, encoding: .utf8) {
                DispatchQueue.main.async {
                    onChunk(str)
                }
            }

            self?.lock.lock()
            self?.runningProcesses.removeValue(forKey: blockID)
            self?.lock.unlock()

            let elapsedMs = Int(Date().timeIntervalSince(start) * 1000)
            let status = proc.terminationStatus
            DispatchQueue.main.async {
                onComplete(status, elapsedMs)
            }
        }
    }

    private func getEnvironment() -> [String: String] {
        lock.lock()
        let cached = cachedEnvironment
        lock.unlock()
        if let cached { return cached }
        let probed = Self.probeLoginShellEnvironment()
        lock.lock()
        cachedEnvironment = probed
        lock.unlock()
        return probed
    }

    private static func probeLoginShellEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let shellPath = env["SHELL"] ?? "/bin/zsh"
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: shellPath)
        proc.arguments = ["-ilc", "env"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            if let output = String(data: data, encoding: .utf8) {
                for line in output.split(separator: "\n") {
                    if let idx = line.firstIndex(of: "=") {
                        let key = String(line[..<idx])
                        let val = String(line[line.index(after: idx)...])
                        if !key.isEmpty && !key.contains(" ") {
                            env[key] = val
                        }
                    }
                }
            }
        } catch {}
        return env
    }
}
