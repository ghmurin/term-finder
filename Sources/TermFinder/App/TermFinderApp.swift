import AppKit
import SwiftUI

@main
struct TermFinderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    private let appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainWindowView(state: appState)
                .frame(minWidth: 960, minHeight: 620)
                .preferredColorScheme(appState.isDark ? .dark : .light)
                .background(WindowAccessor(isDark: appState.isDark))
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 780)
        .commands {
            CommandGroup(after: .toolbar) {
                Button("聚焦命令行") {
                    appState.showCLISidebar = true
                    appState.focusCommandInputTrigger += 1
                }
                .keyboardShortcut("k", modifiers: .command)

                Button("插入选中文件路径") {
                    appState.showCLISidebar = true
                    appState.insertSelectedPaths(fullPath: false)
                }
                .keyboardShortcut("i", modifiers: .command)

                Button("插入选中文件完整路径") {
                    appState.showCLISidebar = true
                    appState.insertSelectedPaths(fullPath: true)
                }
                .keyboardShortcut("i", modifiers: [.command, .option])

                Button("Quick Look 预览") {
                    appState.triggerQuickLook()
                }
                .keyboardShortcut(.space, modifiers: [])

                Button("上一级目录") {
                    appState.goUp()
                }
                .keyboardShortcut(.upArrow, modifiers: .command)

                Button("后退") {
                    appState.goBack()
                }
                .keyboardShortcut("[", modifiers: .command)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// Configures the native NSWindow for borderless warm-paper immersion
private struct WindowAccessor: NSViewRepresentable {
    let isDark: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configureWindow(view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configureWindow(nsView.window)
        }
    }

    private func configureWindow(_ window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = isDark
            ? NSColor(srgbRed: 0x1D / 255.0, green: 0x1C / 255.0, blue: 0x1A / 255.0, alpha: 1.0)
            : NSColor(srgbRed: 0xF5 / 255.0, green: 0xF4 / 255.0, blue: 0xEF / 255.0, alpha: 1.0)
    }
}
