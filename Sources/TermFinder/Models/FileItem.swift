import AppKit
import Foundation

struct FileItem: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    let isDirectory: Bool
    let isHidden: Bool
    let sizeBytes: Int64
    let modifiedDate: Date?
    let kindDescription: String
    let fileExtension: String

    var formattedSize: String {
        if isDirectory && sizeBytes <= 0 {
            return "--"
        }
        return ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var formattedDate: String {
        guard let date = modifiedDate else { return "--" }
        return FileItem.dateFormatter.string(from: date)
    }

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    var mediaCategory: MediaCategory {
        if isDirectory { return .folder }
        let ext = fileExtension.lowercased()
        if ["mp4", "mov", "mkv", "avi", "webm", "m4v"].contains(ext) { return .video }
        if ["png", "jpg", "jpeg", "webp", "gif", "heic", "tiff", "bmp", "svg"].contains(ext) { return .image }
        if ["zip", "tar", "gz", "tgz", "rar", "7z"].contains(ext) { return .archive }
        if ["sh", "zsh", "bash", "command"].contains(ext) { return .shell }
        if ["swift", "js", "mjs", "cjs", "ts", "tsx", "jsx", "json", "md", "txt", "py", "rs", "go", "html", "css", "yml", "yaml", "toml", "xml", "env", "gitignore", "log"].contains(ext)
            || name.hasPrefix(".") && sizeBytes < 65_536 {
            return .text
        }
        return .other
    }

    enum MediaCategory {
        case folder, video, image, archive, shell, text, other
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.doesRelativeDateFormatting = true
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}

struct SmartFileAction: Identifiable {
    let id = UUID()
    let title: String
    let command: String
    let isPrimary: Bool
}

enum ShellQuote {
    static func escape(_ value: String) -> String {
        if value.isEmpty { return "''" }
        let safeSet = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-/@:+"))
        if value.unicodeScalars.allSatisfy({ safeSet.contains($0) }) {
            return value
        }
        let escaped = value.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(escaped)'"
    }
}
