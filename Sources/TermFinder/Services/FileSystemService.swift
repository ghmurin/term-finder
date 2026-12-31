import Foundation

final class DirectoryWatcher {
    private var fileDescriptor: CInt = -1
    private var source: DispatchSourceFileSystemObject?

    func watch(url: URL, onChange: @escaping () -> Void) {
        stop()
        fileDescriptor = open(url.path, O_EVTONLY)
        guard fileDescriptor >= 0 else { return }

        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileDescriptor,
            eventMask: [.write, .delete, .rename, .extend],
            queue: DispatchQueue.global(qos: .utility)
        )
        src.setEventHandler {
            DispatchQueue.main.async {
                onChange()
            }
        }
        src.setCancelHandler { [fd = fileDescriptor] in
            if fd >= 0 { close(fd) }
        }
        source = src
        src.resume()
    }

    func stop() {
        source?.cancel()
        source = nil
        fileDescriptor = -1
    }

    deinit {
        stop()
    }
}

enum FileSystemService {
    static func listDirectory(at url: URL) -> [FileItem] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .isPackageKey,
            .isHiddenKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .localizedTypeDescriptionKey
        ]

        guard let urls = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: []
        ) else {
            return []
        }

        let items: [FileItem] = urls.compactMap { fileURL in
            let values = try? fileURL.resourceValues(forKeys: Set(keys))
            let isDir = (values?.isDirectory ?? false) && !(values?.isPackage ?? false)
            let name = fileURL.lastPathComponent
            let isHidden = (values?.isHidden ?? false) || name.hasPrefix(".")
            let size = Int64(values?.fileSize ?? 0)
            let modDate = values?.contentModificationDate
            let kind = values?.localizedTypeDescription ?? (isDir ? "文件夹" : "文件")
            let ext = fileURL.pathExtension

            return FileItem(
                id: fileURL,
                url: fileURL,
                name: name,
                isDirectory: isDir,
                isHidden: isHidden,
                sizeBytes: size,
                modifiedDate: modDate,
                kindDescription: kind,
                fileExtension: ext
            )
        }

        return items.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory && !rhs.isDirectory
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}
