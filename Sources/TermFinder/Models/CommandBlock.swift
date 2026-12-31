import Foundation

struct CommandBlock: Identifiable {
    let id: UUID
    let cwd: URL
    let command: String
    var output: String
    var exitCode: Int32?
    var durationMs: Int?
    var isRunning: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        cwd: URL,
        command: String,
        output: String = "",
        exitCode: Int32? = nil,
        durationMs: Int? = nil,
        isRunning: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.cwd = cwd
        self.command = command
        self.output = output
        self.exitCode = exitCode
        self.durationMs = durationMs
        self.isRunning = isRunning
        self.createdAt = createdAt
    }

    var cwdDisplayName: String {
        cwd.lastPathComponent.isEmpty ? "/" : cwd.lastPathComponent
    }

    var formattedDuration: String {
        guard let ms = durationMs else { return isRunning ? "运行中…" : "" }
        if ms < 1000 { return "\(ms)ms" }
        return String(format: "%.2fs", Double(ms) / 1000.0)
    }
}
