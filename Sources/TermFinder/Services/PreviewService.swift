import AppKit
import AVFoundation
import Foundation
import ImageIO
import QuickLookThumbnailing
import QuickLookUI

struct FilePreviewData {
    let item: FileItem
    let thumbnail: NSImage?
    let metadata: [(String, String)]
    let textSnippet: String?
    let smartActions: [SmartFileAction]
}

final class PreviewCache {
    static let shared = PreviewCache()
    private let cache = NSCache<NSString, Box>()

    private final class Box {
        let data: FilePreviewData
        init(_ data: FilePreviewData) { self.data = data }
    }

    private init() {
        cache.countLimit = 120
    }

    private func cacheKey(for item: FileItem) -> NSString {
        let ts = item.modifiedDate?.timeIntervalSince1970 ?? 0
        return "\(item.url.path)|\(item.sizeBytes)|\(ts)" as NSString
    }

    func get(for item: FileItem) -> FilePreviewData? {
        cache.object(forKey: cacheKey(for: item))?.data
    }

    func set(_ data: FilePreviewData, for item: FileItem) {
        cache.setObject(Box(data), forKey: cacheKey(for: item))
    }
}

enum PreviewService {
    /// Instant synchronous shell (smart actions + cached data if available) so UI never flashes blank on click.
    static func instantPreview(for item: FileItem) -> FilePreviewData {
        if let cached = PreviewCache.shared.get(for: item) {
            return cached
        }
        return FilePreviewData(
            item: item,
            thumbnail: nil,
            metadata: [],
            textSnippet: nil,
            smartActions: buildSmartActions(for: item)
        )
    }

    static func loadPreview(for item: FileItem) async -> FilePreviewData {
        if let cached = PreviewCache.shared.get(for: item) {
            return cached
        }

        let data: FilePreviewData
        switch item.mediaCategory {
        case .video:
            data = await loadVideoPreview(for: item)
        case .image:
            data = await loadImagePreview(for: item)
        case .archive:
            data = await loadArchivePreview(for: item)
        case .folder:
            data = await loadFolderPreview(for: item)
        case .shell:
            data = await loadTextPreview(for: item, isShell: true)
        case .text, .other:
            data = await loadTextPreview(for: item, isShell: false)
        }

        if !Task.isCancelled {
            PreviewCache.shared.set(data, for: item)
        }
        return data
    }

    static func buildSmartActions(for item: FileItem) -> [SmartFileAction] {
        let escaped = ShellQuote.escape(item.name)
        let stem = item.url.deletingPathExtension().lastPathComponent

        switch item.mediaCategory {
        case .video:
            return [
                SmartFileAction(title: "ffmpeg 压缩体积", command: "ffmpeg -i \(escaped) -crf 28 \(ShellQuote.escape(stem + "-small.mp4"))", isPrimary: true),
                SmartFileAction(title: "提取 MP3", command: "ffmpeg -i \(escaped) -vn -q:a 2 \(ShellQuote.escape(stem + ".mp3"))", isPrimary: false),
                SmartFileAction(title: "截封面图", command: "ffmpeg -i \(escaped) -ss 00:00:02 -vframes 1 \(ShellQuote.escape(stem + "-cover.jpg"))", isPrimary: false),
                SmartFileAction(title: "转 GIF", command: "ffmpeg -i \(escaped) -vf \"fps=12,scale=640:-1\" \(ShellQuote.escape(stem + ".gif"))", isPrimary: false)
            ]
        case .image:
            return [
                SmartFileAction(title: "缩小至 1280px", command: "sips -Z 1280 \(escaped) --out \(ShellQuote.escape(stem + "-small." + item.fileExtension))", isPrimary: true),
                SmartFileAction(title: "转 JPG 压缩", command: "sips -s format jpeg -s formatOptions 82 \(escaped) --out \(ShellQuote.escape(stem + ".jpg"))", isPrimary: false),
                SmartFileAction(title: "查看图像信息", command: "sips -g all \(escaped)", isPrimary: false)
            ]
        case .archive:
            return [
                SmartFileAction(title: "解压到当前目录", command: "unzip \(escaped)", isPrimary: true),
                SmartFileAction(title: "解压到同名文件夹", command: "unzip \(escaped) -d \(ShellQuote.escape(stem))", isPrimary: false),
                SmartFileAction(title: "查看完整列表", command: "unzip -l \(escaped)", isPrimary: false)
            ]
        case .folder:
            return [
                SmartFileAction(title: "统计子目录体积", command: "du -sh \(escaped)", isPrimary: true),
                SmartFileAction(title: "打包为 ZIP", command: "zip -r \(ShellQuote.escape(item.name + ".zip")) \(escaped) -x '*.DS_Store'", isPrimary: false)
            ]
        case .shell:
            return [
                SmartFileAction(title: "赋权并运行", command: "chmod +x \(escaped) && ./\(escaped)", isPrimary: true)
            ]
        case .text, .other:
            let ext = item.fileExtension.lowercased()
            if ext == "js" || ext == "mjs" || ext == "cjs" {
                return [SmartFileAction(title: "用 Node 运行", command: "node \(escaped)", isPrimary: true)]
            } else if item.name == ".DS_Store" {
                return [SmartFileAction(title: "清理此文件", command: "rm .DS_Store", isPrimary: true)]
            } else if item.mediaCategory == .text {
                return [SmartFileAction(title: "统计行数", command: "wc -l \(escaped)", isPrimary: true)]
            }
            return []
        }
    }

    // Fast hardware-accelerated OS thumbnail via QLThumbnailGenerator
    private static func quickLookThumbnail(for url: URL, maxSize: CGSize = CGSize(width: 320, height: 220)) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: maxSize,
            scale: 2.0,
            representationTypes: .thumbnail
        )
        return await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { rep, _ in
                continuation.resume(returning: rep?.nsImage)
            }
        }
    }

    private static func loadVideoPreview(for item: FileItem) async -> FilePreviewData {
        let actions = buildSmartActions(for: item)

        async let qlThumb = quickLookThumbnail(for: item.url)
        async let metaTask: [(String, String)] = Task.detached(priority: .userInitiated) {
            let asset = AVURLAsset(url: item.url)
            var meta: [(String, String)] = []
            if let duration = try? await asset.load(.duration) {
                let rawSecs = CMTimeGetSeconds(duration)
                let secs = Int(rawSecs.isFinite ? rawSecs : 0)
                meta.append(("时长", String(format: "%02d:%02d", secs / 60, secs % 60)))
            }
            if let tracks = try? await asset.loadTracks(withMediaType: .video), let track = tracks.first {
                if let naturalSize = try? await track.load(.naturalSize) {
                    meta.append(("分辨率", "\(Int(abs(naturalSize.width))) × \(Int(abs(naturalSize.height)))"))
                }
                if let rate = try? await track.load(.estimatedDataRate), rate > 0 {
                    meta.append(("码率", String(format: "%.1f Mbps", rate / 1_000_000)))
                }
            }
            return meta
        }.value

        var thumb = await qlThumb
        let meta = await metaTask

        // Fallback to instant keyframe if QLThumbnailGenerator returns nil
        if thumb == nil && !Task.isCancelled {
            thumb = await Task.detached(priority: .userInitiated) {
                let asset = AVURLAsset(url: item.url)
                let gen = AVAssetImageGenerator(asset: asset)
                gen.appliesPreferredTrackTransform = true
                gen.maximumSize = CGSize(width: 320, height: 220)
                gen.requestedTimeToleranceBefore = .positiveInfinity
                gen.requestedTimeToleranceAfter = .positiveInfinity
                if let cgImg = try? gen.copyCGImage(at: .zero, actualTime: nil) {
                    return NSImage(cgImage: cgImg, size: NSSize(width: cgImg.width, height: cgImg.height))
                }
                return nil
            }.value
        }

        return FilePreviewData(
            item: item,
            thumbnail: thumb,
            metadata: meta,
            textSnippet: nil,
            smartActions: actions
        )
    }

    private static func loadImagePreview(for item: FileItem) async -> FilePreviewData {
        let actions = buildSmartActions(for: item)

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
                // Use embedded thumbnail first if available; otherwise downsample quickly to 320px
                let opts: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
                    kCGImageSourceThumbnailMaxPixelSize: 320,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ]
                if let cgThumb = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                    thumb = NSImage(cgImage: cgThumb, size: NSSize(width: cgThumb.width, height: cgThumb.height))
                }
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
        let actions = buildSmartActions(for: item)
        let snippet: String = await Task.detached(priority: .userInitiated) {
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
                    return lines.map { "├─ \($0)" }.joined(separator: "\n")
                }
            } catch {}
            return "无法读取压缩包内容"
        }.value

        return FilePreviewData(item: item, thumbnail: nil, metadata: [], textSnippet: snippet, smartActions: actions)
    }

    /// Ultra-fast folder peek: single readdir + only inspect first 10 names (no full directory stat/sort).
    private static func loadFolderPreview(for item: FileItem) async -> FilePreviewData {
        let actions = buildSmartActions(for: item)
        let snippet: String = await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            guard let names = try? fm.contentsOfDirectory(atPath: item.url.path) else {
                return "（无法访问此文件夹）"
            }
            if names.isEmpty { return "（空文件夹）" }
            let visible = names.filter { !$0.hasPrefix(".") }
            let sample = (visible.isEmpty ? names : visible).prefix(10)
            let lines = sample.map { name -> String in
                let childURL = item.url.appendingPathComponent(name)
                var isDir: ObjCBool = false
                fm.fileExists(atPath: childURL.path, isDirectory: &isDir)
                return "\(isDir.boolValue ? "📁" : "📄") \(name)"
            }
            var text = lines.joined(separator: "\n")
            if names.count > sample.count {
                text += "\n… 共 \(names.count) 个项目"
            }
            return text
        }.value

        return FilePreviewData(item: item, thumbnail: nil, metadata: [], textSnippet: snippet, smartActions: actions)
    }

    private static func loadTextPreview(for item: FileItem, isShell: Bool) async -> FilePreviewData {
        let actions = buildSmartActions(for: item)
        let snippet: String = await Task.detached(priority: .userInitiated) {
            guard let handle = try? FileHandle(forReadingFrom: item.url) else {
                return "[\(item.kindDescription)] \(item.name)"
            }
            defer { try? handle.close() }
            let data = (try? handle.read(upToCount: 6_144)) ?? Data()
            if data.isEmpty { return "（空文件）" }
            if data.contains(0) {
                return "[\(item.kindDescription)] 二进制文件 · \(item.formattedSize)"
            }
            if let text = String(data: data, encoding: .utf8) {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? "（空白文本）" : String(trimmed.prefix(1_600))
            }
            return "[\(item.kindDescription)] \(item.formattedSize)"
        }.value

        return FilePreviewData(item: item, thumbnail: nil, metadata: [], textSnippet: snippet, smartActions: actions)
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
