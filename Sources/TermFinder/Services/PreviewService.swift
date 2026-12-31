import AppKit
import AVFoundation
import Foundation
import ImageIO
import QuickLookUI

struct FilePreviewData {
    let item: FileItem
    let thumbnail: NSImage?
    let metadata: [(String, String)]
    let textSnippet: String?
    let smartActions: [SmartFileAction]
}

enum PreviewService {
    static func loadPreview(for item: FileItem) async -> FilePreviewData {
        switch item.mediaCategory {
        case .video:
            return await loadVideoPreview(for: item)
        case .image:
            return await loadImagePreview(for: item)
        case .archive:
            return await loadArchivePreview(for: item)
        case .folder:
            return await loadFolderPreview(for: item)
        case .shell:
            return await loadTextPreview(for: item, isShell: true)
        case .text, .other:
            return await loadTextPreview(for: item, isShell: false)
        }
    }

    private static func loadVideoPreview(for item: FileItem) async -> FilePreviewData {
        let escaped = ShellQuote.escape(item.name)
        let stem = item.url.deletingPathExtension().lastPathComponent
        let actions = [
            SmartFileAction(title: "ffmpeg 压缩体积", command: "ffmpeg -i \(escaped) -crf 28 \(ShellQuote.escape(stem + "-small.mp4"))", isPrimary: true),
            SmartFileAction(title: "提取 MP3", command: "ffmpeg -i \(escaped) -vn -q:a 2 \(ShellQuote.escape(stem + ".mp3"))", isPrimary: false),
            SmartFileAction(title: "截封面图", command: "ffmpeg -i \(escaped) -ss 00:00:02 -vframes 1 \(ShellQuote.escape(stem + "-cover.jpg"))", isPrimary: false),
            SmartFileAction(title: "转 GIF", command: "ffmpeg -i \(escaped) -vf \"fps=12,scale=640:-1\" \(ShellQuote.escape(stem + ".gif"))", isPrimary: false)
        ]

        let result: (NSImage?, [(String, String)]) = await Task.detached(priority: .userInitiated) {
            let asset = AVURLAsset(url: item.url)
            var meta: [(String, String)] = []

            if let duration = try? await asset.load(.duration) {
                let secs = Int(CMTimeGetSeconds(duration).isFinite ? CMTimeGetSeconds(duration) : 0)
                let mm = secs / 60
                let ss = secs % 60
                meta.append(("时长", String(format: "%02d:%02d", mm, ss)))
            }

            if let tracks = try? await asset.loadTracks(withMediaType: .video), let track = tracks.first {
                if let naturalSize = try? await track.load(.naturalSize) {
                    meta.append(("分辨率", "\(Int(abs(naturalSize.width))) × \(Int(abs(naturalSize.height)))"))
                }
                if let rate = try? await track.load(.estimatedDataRate), rate > 0 {
                    meta.append(("码率", String(format: "%.1f Mbps", rate / 1_000_000)))
                }
            }

            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 420, height: 280)
            let time = CMTime(seconds: 1.0, preferredTimescale: 600)
            var thumb: NSImage?
            if let cgImg = try? generator.copyCGImage(at: time, actualTime: nil) {
                thumb = NSImage(cgImage: cgImg, size: NSSize(width: cgImg.width, height: cgImg.height))
            }
            return (thumb, meta)
        }.value

        return FilePreviewData(
            item: item,
            thumbnail: result.0,
            metadata: result.1,
            textSnippet: nil,
            smartActions: actions
        )
    }

    private static func loadImagePreview(for item: FileItem) async -> FilePreviewData {
        let escaped = ShellQuote.escape(item.name)
        let stem = item.url.deletingPathExtension().lastPathComponent
        let actions = [
            SmartFileAction(title: "缩小至 1280px", command: "sips -Z 1280 \(escaped) --out \(ShellQuote.escape(stem + "-small." + item.fileExtension))", isPrimary: true),
            SmartFileAction(title: "转 JPG 压缩", command: "sips -s format jpeg -s formatOptions 82 \(escaped) --out \(ShellQuote.escape(stem + ".jpg"))", isPrimary: false),
            SmartFileAction(title: "查看图像信息", command: "sips -g all \(escaped)", isPrimary: false)
        ]

        let result: (NSImage?, [(String, String)]) = await Task.detached(priority: .userInitiated) {
            var meta: [(String, String)] = []
            var thumb: NSImage?

            if let src = CGImageSourceCreateWithURL(item.url as CFURL, nil) {
                if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
                    if let w = props[kCGImagePropertyPixelWidth] as? Int,
                       let h = props[kCGImagePropertyPixelHeight] as? Int {
                        meta.append(("分辨率", "\(w) × \(h)"))
                    }
                    if let profile = props[kCGImagePropertyProfileName] as? String {
                        meta.append(("色彩", profile))
                    }
                }
                let opts: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 420,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ]
                if let cgThumb = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                    thumb = NSImage(cgImage: cgThumb, size: NSSize(width: cgThumb.width, height: cgThumb.height))
                }
            }
            if thumb == nil {
                thumb = NSImage(contentsOf: item.url)
            }
            return (thumb, meta)
        }.value

        return FilePreviewData(
            item: item,
            thumbnail: result.0,
            metadata: result.1,
            textSnippet: nil,
            smartActions: actions
        )
    }

    private static func loadArchivePreview(for item: FileItem) async -> FilePreviewData {
        let escaped = ShellQuote.escape(item.name)
        let stem = item.url.deletingPathExtension().lastPathComponent
        let actions = [
            SmartFileAction(title: "解压到当前目录", command: "unzip \(escaped)", isPrimary: true),
            SmartFileAction(title: "解压到同名文件夹", command: "unzip \(escaped) -d \(ShellQuote.escape(stem))", isPrimary: false),
            SmartFileAction(title: "查看完整列表", command: "unzip -l \(escaped)", isPrimary: false)
        ]

        let snippet: String = await Task.detached(priority: .utility) {
            guard item.fileExtension.lowercased() == "zip" else {
                return "[\(item.kindDescription)] \(item.name)\n大小：\(item.formattedSize)"
            }
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
            proc.arguments = ["-1", item.url.path]
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = Pipe()
            do {
                try proc.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                if let text = String(data: data, encoding: .utf8) {
                    let lines = text.split(separator: "\n").prefix(12)
                    if lines.isEmpty { return "（空归档）" }
                    let body = lines.map { "├─ \($0)" }.joined(separator: "\n")
                    return body
                }
            } catch {}
            return "无法读取压缩包内容"
        }.value

        return FilePreviewData(
            item: item,
            thumbnail: nil,
            metadata: [],
            textSnippet: snippet,
            smartActions: actions
        )
    }

    private static func loadFolderPreview(for item: FileItem) async -> FilePreviewData {
        let escaped = ShellQuote.escape(item.name)
        let actions = [
            SmartFileAction(title: "统计子目录体积", command: "du -sh \(escaped)", isPrimary: true),
            SmartFileAction(title: "打包为 ZIP", command: "zip -r \(ShellQuote.escape(item.name + ".zip")) \(escaped) -x '*.DS_Store'", isPrimary: false)
        ]

        let snippet: String = await Task.detached(priority: .utility) {
            let children = FileSystemService.listDirectory(at: item.url)
            if children.isEmpty { return "（空文件夹）" }
            let previewLines = children.prefix(10).map { child in
                let prefix = child.isDirectory ? "📁" : "📄"
                return "\(prefix) \(child.name)   \(child.formattedSize)"
            }
            var text = previewLines.joined(separator: "\n")
            if children.count > 10 {
                text += "\n… 共 \(children.count) 个项目"
            }
            return text
        }.value

        return FilePreviewData(
            item: item,
            thumbnail: nil,
            metadata: [],
            textSnippet: snippet,
            smartActions: actions
        )
    }

    private static func loadTextPreview(for item: FileItem, isShell: Bool) async -> FilePreviewData {
        let escaped = ShellQuote.escape(item.name)
        var actions: [SmartFileAction] = []
        if isShell {
            actions.append(SmartFileAction(title: "赋权并运行", command: "chmod +x \(escaped) && ./\(escaped)", isPrimary: true))
        } else if item.fileExtension.lowercased() == "js" || item.fileExtension.lowercased() == "mjs" {
            actions.append(SmartFileAction(title: "用 Node 运行", command: "node \(escaped)", isPrimary: true))
        } else if item.name == ".DS_Store" {
            actions.append(SmartFileAction(title: "清理此文件", command: "rm .DS_Store", isPrimary: true))
        } else if item.mediaCategory == .text {
            actions.append(SmartFileAction(title: "统计行数", command: "wc -l \(escaped)", isPrimary: true))
        }

        let snippet: String = await Task.detached(priority: .utility) {
            guard let handle = try? FileHandle(forReadingFrom: item.url) else {
                return "[\(item.kindDescription)] \(item.name)"
            }
            defer { try? handle.close() }
            let data = (try? handle.read(upToCount: 8_192)) ?? Data()
            if data.isEmpty { return "（空文件）" }
            // Check for binary NUL bytes
            if data.contains(0) {
                return "[\(item.kindDescription)] 二进制文件 · \(item.formattedSize)"
            }
            if let text = String(data: data, encoding: .utf8) {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? "（空白文本）" : String(trimmed.prefix(1_800))
            }
            return "[\(item.kindDescription)] \(item.formattedSize)"
        }.value

        return FilePreviewData(
            item: item,
            thumbnail: nil,
            metadata: [],
            textSnippet: snippet,
            smartActions: actions
        )
    }
}

// MARK: - Native macOS Quick Look Controller

final class QuickLookController: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = QuickLookController()
    private var previewURLs: [URL] = []

    func toggle(urls: [URL]) {
        guard !urls.isEmpty else { return }
        self.previewURLs = urls
        guard let panel = QLPreviewPanel.shared() else { return }
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            panel.dataSource = self
            panel.delegate = self
            panel.reloadData()
            panel.makeKeyAndOrderFront(nil)
        }
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        previewURLs.count
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        previewURLs[index] as NSURL
    }
}
