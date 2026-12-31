import SwiftUI

struct MainWindowView: View {
    @Bindable var state: AppState
    private var _isHoveringColResizer = State(initialValue: false)
    private var _isHoveringRowResizer = State(initialValue: false)
    private var isHoveringColResizer: Bool {
        get { _isHoveringColResizer.wrappedValue }
        nonmutating set { _isHoveringColResizer.wrappedValue = newValue }
    }
    private var isHoveringRowResizer: Bool {
        get { _isHoveringRowResizer.wrappedValue }
        nonmutating set { _isHoveringRowResizer.wrappedValue = newValue }
    }

    var body: some View {
        let theme = state.theme

        VStack(spacing: 0) {
            ToolbarView(state: state)

            HStack(spacing: 0) {
                LeftSidebarView(state: state)

                // Center file pane + bottom visual dock + status bar
                VStack(spacing: 0) {
                    FileBrowserView(state: state)

                    // Invisible vertical drag handle for visual dock
                    if !state.dockCollapsed {
                        Rectangle()
                            .fill(isHoveringRowResizer ? theme.accentSoft : Color.clear)
                            .frame(height: 6)
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                isHoveringRowResizer = hovering
                                if hovering { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                            }
                            .gesture(
                                DragGesture(minimumDistance: 1)
                                    .onChanged { value in
                                        let next = state.dockHeight - value.translation.height
                                        state.dockHeight = min(400, max(190, next))
                                    }
                            )
                    }

                    VisualDockView(state: state)

                    // Minimal status bar
                    HStack {
                        let selText = state.selectedIDs.isEmpty ? "" : " · 已选中 \(state.selectedIDs.count) 项"
                        Text("\(state.normalItems.count) 个常规项 · \(state.hiddenItems.count) 个隐藏项\(selText)")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.textMuted)
                        Spacer()
                        HStack(spacing: 12) {
                            shortcutHint("⌘", "多选", theme: theme)
                            shortcutHint("Space", "大窗预览", theme: theme)
                            shortcutHint("⌘K", "命令行", theme: theme)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 26)
                }

                // Invisible horizontal drag handle for CLI sidebar
                if state.showCLISidebar {
                    Rectangle()
                        .fill(isHoveringColResizer ? theme.accentSoft : Color.clear)
                        .frame(width: 6)
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            isHoveringColResizer = hovering
                            if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
                        }
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { value in
                                    let next = state.cliWidth - value.translation.width
                                    state.cliWidth = min(600, max(300, next))
                                }
                        )

                    CommandSidebarView(state: state)
                }
            }
        }
        .background(theme.canvas)
        .ignoresSafeArea(.container, edges: .top)
    }

    private func shortcutHint(_ key: String, _ label: String, theme: AppTheme) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(theme.pill, in: RoundedRectangle(cornerRadius: 4))
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(theme.textMuted)
        }
    }
}
