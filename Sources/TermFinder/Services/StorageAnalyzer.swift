import Foundation

struct StorageEntry: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    let bytes: Int64
    let isDirectory: Bool

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

enum StorageAnalyzer {
    /// Computes top-level item sizes in a directory. Files are instant; subfolders are summed asynchronously with cancellation.
    static func analyze(items: [FileItem]) async -> ([StorageEntry], Int64) {
        var entries: [StorageEntry] = []
        entries.reserveCapacity(items.count)

        for item in items {
            if Task.isCancelled { return ([], 0) }
            let size: Int64
            if item.isDirectory {
                size = await computeFolderSize(url: item.url, maxFiles: 8_000)
            } else {
                size = max(0, item.sizeBytes)
            }
            entries.append(StorageEntry(
                id: item.url,
                url: item.url,
                name: item.name,
                bytes: size,
                isDirectory: item.isDirectory
            ))
        }

        if Task.isCancelled { return ([], 0) }
        entries.sort { $0.bytes > $1.bytes }
        let total = entries.reduce(Int64(0)) { $0 + $1.bytes }
        return (entries, total)
    }

    private static func computeFolderSize(url: URL, maxFiles: Int) async -> Int64 {
        await Task.detached(priority: .utility) {
            let fm = FileManager.default
            guard let enumerator = fm.enumerator(
                at: url,
                includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey],
                options: [.skipsPackageDescendants]
            ) else {
                return Int64(0)
            }

            var total: Int64 = 0
            var count = 0
            for case let fileURL as URL in enumerator {
                if Task.isCancelled { return total }
                count += 1
                if count > maxFiles { break }
                if let vals = try? fileURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]),
                   vals.isRegularFile == true {
                    let s = vals.totalFileAllocatedSize ?? vals.fileAllocatedSize ?? 0
                    total += Int64(s)
                }
            }
            return total
        }.value
    }
}
