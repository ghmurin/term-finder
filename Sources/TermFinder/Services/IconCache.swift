import AppKit
import Foundation

/// Thread-safe in-memory icon cache to avoid repeated main-thread LaunchServices IPC on every SwiftUI re-render.
final class IconCache {
    static let shared = IconCache()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 512
    }

    func icon(for item: FileItem) -> NSImage {
        let key: String
        if item.isDirectory {
            // Standard folders share one cached icon unless it's a special system folder or .app bundle
            let ext = item.fileExtension.lowercased()
            if ext.isEmpty && !isSpecialFolder(item.url) {
                key = "__generic_folder__"
            } else {
                key = "path:\(item.url.path)"
            }
        } else {
            let ext = item.fileExtension.lowercased()
            if ext.isEmpty {
                key = "__generic_file__"
            } else if ext == "icns" || ext == "app" {
                key = "path:\(item.url.path)"
            } else {
                key = "ext:\(ext)"
            }
        }

        if let cached = cache.object(forKey: key as NSString) {
            return cached
        }

        let img = NSWorkspace.shared.icon(forFile: item.url.path)
        cache.setObject(img, forKey: key as NSString)
        return img
    }

    private func isSpecialFolder(_ url: URL) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let specials = [
            home + "/Desktop",
            home + "/Documents",
            home + "/Downloads",
            home + "/Movies",
            home + "/Music",
            home + "/Pictures",
            "/Applications"
        ]
        return specials.contains(url.path)
    }
}
