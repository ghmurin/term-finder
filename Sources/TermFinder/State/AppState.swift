import AppKit
import Foundation
import Observation

enum ViewMode: String, CaseIterable {
    case list = "列表"
    case grid = "图标"
}

struct SidebarPlace: Identifiable, Hashable {
    let id: URL
    let title: String
    let systemImage: String
    let url: URL
}

@Observable
@MainActor
final class AppState {
    var currentURL: URL
    var backStack: [URL] = []
    var items: [FileItem] = []
    var selectedIDs: Set<URL> = []
    var viewMode: ViewMode = .grid
    var searchFilter: String = ""
    var isDark: Bool = false

    // Hidden files section (always crisp, non-ghostly, collapsible)
    var showHiddenSection: Bool = true

    // Panels visibility & layout
    var showCLISidebar: Bool = true
    var dockCollapsed: Bool = false
    var cliWidth: CGFloat = 385
    var dockHeight: CGFloat = 232

    // Storage visualization state
    var storageEntries: [StorageEntry] = []
    var totalStorageBytes: Int64 = 0
    var isAnalyzingStorage: Bool = false

    // Selected file preview state
    var previewData: FilePreviewData?

    // Command sidebar state
    var blocks: [CommandBlock] = []
    var commandInput: String = ""
    var commandHistory: [String] = []
    var historyCursor: Int = 0
    var commandSearch: String = ""
    var selectedCategory: String = "全部"
    var isLibraryExpanded: Bool = false

    // Focus trigger counters
    var focusCommandInputTrigger: Int = 0

    let favorites: [SidebarPlace]
    let quickPlaces: [SidebarPlace]

    private let watcher = DirectoryWatcher()
    private let shellRunner = ShellRunner()
    private var storageTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?

    var theme: AppTheme { AppTheme(isDark: isDark) }

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let downloads = home.appendingPathComponent("Downloads")
        let documents = home.appendingPathComponent("Documents")
        let desktop = home.appendingPathComponent("Desktop")
        let termFinder = documents.appendingPathComponent("term-finder")

        self.favorites = [
            SidebarPlace(id: downloads, title: "下载", systemImage: "arrow.down.circle", url: downloads),
            SidebarPlace(id: documents, title: "文稿", systemImage: "doc", url: documents),
            SidebarPlace(id: desktop, title: "桌面", systemImage: "menubar.dock.rectangle", url: desktop),
            SidebarPlace(id: home, title: "个人目录", systemImage: "house", url: home)
        ]

        var quick: [SidebarPlace] = []
        if FileManager.default.fileExists(atPath: termFinder.path) {
            quick.append(SidebarPlace(id: termFinder, title: "term-finder", systemImage: "terminal", url: termFinder))
        }
        let applications = URL(fileURLWithPath: "/Applications")
        quick.append(SidebarPlace(id: applications, title: "应用程序", systemImage: "square.grid.2x2", url: applications))
        self.quickPlaces = quick

        self.currentURL = FileManager.default.fileExists(atPath: downloads.path) ? downloads : home
        self.shellRunner.preloadEnvironment()
        loadCurrentDirectory(selectFirst: true)
    }

    // MARK: - Derived Collections

    var filteredItems: [FileItem] {
        let q = searchFilter.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    var normalItems: [FileItem] {
        filteredItems.filter { !$0.isHidden }
    }

    var hiddenItems: [FileItem] {
        filteredItems.filter { $0.isHidden }
    }

    var selectedItems: [FileItem] {
        items.filter { selectedIDs.contains($0.id) }
    }

    var filteredPresets: [CommandPreset] {
        let q = commandSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return CommandPreset.builtIn.filter { preset in
            let catMatch = selectedCategory == "全部" || preset.category == selectedCategory
            let qMatch = q.isEmpty
                || preset.title.lowercased().contains(q)
                || preset.command.lowercased().contains(q)
                || preset.tags.lowercased().contains(q)
            return catMatch && qMatch
        }
    }

    var shortCWD: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let p = currentURL.path
        if p == home { return "~" }
        if p.hasPrefix(home + "/") {
            return "~" + p.dropFirst(home.count)
        }
        return p
    }

    var breadcrumbs: [(String, URL)] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let path = currentURL.path
        var result: [(String, URL)] = []

        if path.hasPrefix(home.path) {
            result.append(("~", home))
            let remainder = String(path.dropFirst(home.path.count))
            let parts = remainder.split(separator: "/").map(String.init)
            var acc = home
            for part in parts {
                acc = acc.appendingPathComponent(part)
                result.append((part, acc))
            }
        } else {
            let parts = currentURL.pathComponents
            var acc = URL(fileURLWithPath: "/")
            for (idx, part) in parts.enumerated() {
                if idx == 0 {
                    result.append(("/", acc))
                } else {
                    acc = acc.appendingPathComponent(part)
                    result.append((part, acc))
                }
            }
        }
        return result
    }

    var canGoUp: Bool {
        currentURL.path != "/"
    }

    // MARK: - Navigation

    func navigate(to url: URL, pushHistory: Bool = true) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return
        }
        if pushHistory && currentURL != url {
            backStack.append(currentURL)
        }
        currentURL = url
        searchFilter = ""
        selectedIDs.removeAll()
        loadCurrentDirectory(selectFirst: true)
    }

    func goBack() {
        guard let prev = backStack.popLast() else { return }
        navigate(to: prev, pushHistory: false)
    }

    func goUp() {
        guard canGoUp else { return }
        let parent = currentURL.deletingLastPathComponent()
        navigate(to: parent)
    }

    func openItem(_ item: FileItem) {
        if item.isDirectory {
            navigate(to: item.url)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    func loadCurrentDirectory(selectFirst: Bool = false) {
        let loaded = FileSystemService.listDirectory(at: currentURL)
        self.items = loaded

        if selectFirst {
            if let first = loaded.first(where: { !$0.isHidden }) ?? loaded.first {
                self.selectedIDs = [first.id]
            } else {
                self.selectedIDs = []
            }
        } else {
            let validSet = Set(loaded.map(\.id))
            self.selectedIDs = self.selectedIDs.intersection(validSet)
        }

        watcher.watch(url: currentURL) { [weak self] in
            self?.refreshDirectorySilently()
        }

        refreshStorageAnalysis()
        refreshPreview()
    }

    func refreshDirectorySilently() {
        let loaded = FileSystemService.listDirectory(at: currentURL)
        self.items = loaded
        let validSet = Set(loaded.map(\.id))
        self.selectedIDs = self.selectedIDs.intersection(validSet)
        refreshStorageAnalysis()
        refreshPreview()
    }

    // MARK: - Selection

    private var lastClickID: URL?
    private var lastClickTime: TimeInterval = 0

    func handleItemTap(_ item: FileItem) {
        let flags = NSEvent.modifierFlags
        let multi = flags.contains(.command) || flags.contains(.shift)
        let now = Date.timeIntervalSinceReferenceDate

        if !multi && lastClickID == item.id && (now - lastClickTime) <= NSEvent.doubleClickInterval {
            lastClickID = nil
            lastClickTime = 0
            openItem(item)
            return
        }

        lastClickID = item.id
        lastClickTime = now
        selectItem(item, multi: multi)
    }

    func selectItem(_ item: FileItem, multi: Bool) {
        if multi {
            if selectedIDs.contains(item.id) {
                selectedIDs.remove(item.id)
            } else {
                selectedIDs.insert(item.id)
            }
        } else {
            selectedIDs = [item.id]
        }
        refreshPreview()
    }

    func selectByURL(_ url: URL) {
        selectedIDs = [url]
        refreshPreview()
    }

    func triggerQuickLook() {
        let urls = selectedItems.map(\.url)
        if !urls.isEmpty {
            QuickLookController.shared.toggle(urls: urls)
        }
    }

    // MARK: - Storage & Preview

    private func refreshStorageAnalysis() {
        storageTask?.cancel()
        let snapshot = items
        isAnalyzingStorage = true
        storageTask = Task(priority: .background) {
            let (entries, total) = await StorageAnalyzer.analyze(items: snapshot)
            if Task.isCancelled { return }
            self.storageEntries = entries
            self.totalStorageBytes = total
            self.isAnalyzingStorage = false
        }
    }

    private func refreshPreview() {
        previewTask?.cancel()
        guard selectedItems.count == 1, let single = selectedItems.first else {
            previewData = nil
            return
        }

        // Instant hit from memory cache or immediate smart-actions shell (0ms latency)
        if let cached = PreviewCache.shared.get(for: single) {
            self.previewData = cached
            return
        }

        self.previewData = PreviewService.instantPreview(for: single)
        previewTask = Task(priority: .userInitiated) {
            let data = await PreviewService.loadPreview(for: single)
            if Task.isCancelled { return }
            self.previewData = data
        }
    }

    // MARK: - Command Sidebar Actions

    func fillCommand(_ cmd: String) {
        commandInput = cmd
        focusCommandInputTrigger += 1
    }

    func insertSelectedPaths(fullPath: Bool = false) {
        let selected = selectedItems
        guard !selected.isEmpty else { return }
        let joined = selected.map { item in
            let raw = fullPath ? item.url.path : item.name
            return ShellQuote.escape(raw)
        }.joined(separator: " ")

        if commandInput.isEmpty {
            commandInput = joined
        } else if commandInput.hasSuffix(" ") {
            commandInput += joined
        } else {
            commandInput += " " + joined
        }
        focusCommandInputTrigger += 1
    }

    func runCurrentCommand() {
        let cmd = commandInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else { return }
        commandInput = ""
        runCommand(cmd)
    }

    func runCommand(_ raw: String) {
        let cmd = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else { return }

        if cmd == "clear" {
            blocks.removeAll()
            return
        }

        // Handle simple `cd <path>` directly to sync directory!
        if cmd == "cd" || cmd.hasPrefix("cd ") {
            let arg = String(cmd.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
            let targetURL: URL
            if arg.isEmpty || arg == "~" {
                targetURL = FileManager.default.homeDirectoryForCurrentUser
            } else if arg.hasPrefix("~/") {
                targetURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(String(arg.dropFirst(2)))
            } else if arg.hasPrefix("/") {
                targetURL = URL(fileURLWithPath: arg)
            } else {
                targetURL = currentURL.appendingPathComponent(arg).standardizedFileURL
            }
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: targetURL.path, isDirectory: &isDir), isDir.boolValue {
                navigate(to: targetURL)
                blocks.append(CommandBlock(cwd: targetURL, command: cmd, output: "已切换到 \(shortCWD)", exitCode: 0, durationMs: 1, isRunning: false))
                return
            }
        }

        commandHistory.append(cmd)
        historyCursor = commandHistory.count

        let block = CommandBlock(cwd: currentURL, command: cmd)
        blocks.append(block)
        let blockID = block.id
        let selectedSnapshot = selectedItems

        shellRunner.run(
            blockID: blockID,
            command: cmd,
            cwd: currentURL,
            selectedFiles: selectedSnapshot,
            onChunk: { [weak self] chunk in
                guard let self, let idx = self.blocks.firstIndex(where: { $0.id == blockID }) else { return }
                self.blocks[idx].output += chunk
            },
            onComplete: { [weak self] status, durationMs in
                guard let self, let idx = self.blocks.firstIndex(where: { $0.id == blockID }) else { return }
                self.blocks[idx].exitCode = status
                self.blocks[idx].durationMs = durationMs
                self.blocks[idx].isRunning = false
                if self.blocks[idx].output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.blocks[idx].output = status == 0 ? "（执行完成，无输出）" : "（退出码：\(status)）"
                }
                self.refreshDirectorySilently()
            }
        )
    }

    func stopCommand(_ blockID: UUID) {
        shellRunner.cancel(blockID: blockID)
    }

    func historyPrevious() {
        guard !commandHistory.isEmpty else { return }
        if historyCursor > 0 {
            historyCursor -= 1
            commandInput = commandHistory[historyCursor]
        }
    }

    func historyNext() {
        guard !commandHistory.isEmpty else { return }
        if historyCursor < commandHistory.count - 1 {
            historyCursor += 1
            commandInput = commandHistory[historyCursor]
        } else {
            historyCursor = commandHistory.count
            commandInput = ""
        }
    }
}
