import AppKit
import SwiftUI

struct CommandSidebarView: View {
    @Bindable var state: AppState
    @FocusState private var isInputFocused: Bool
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        let theme = state.theme

        VStack(spacing: 0) {
            // Top CWD & Clear bar
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.green)
                        .frame(width: 6, height: 6)
                    Text(state.shortCWD)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(theme.pill, in: RoundedRectangle(cornerRadius: 6))

                Spacer()

                Button("清空") {
                    state.blocks.removeAll()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // Collapsible Searchable Command Library
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.textMuted)
                        TextField("搜索常用命令…", text: $state.commandSearch)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundStyle(theme.textPrimary)
                            .focused($isSearchFocused)
                            .onChange(of: isSearchFocused) { _, focused in
                                if focused && !state.isLibraryExpanded {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        state.isLibraryExpanded = true
                                    }
                                }
                            }
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(theme.pill, in: RoundedRectangle(cornerRadius: 8))

                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            state.isLibraryExpanded.toggle()
                            if !state.isLibraryExpanded {
                                state.commandSearch = ""
                                isSearchFocused = false
                            }
                        }
                    } label: {
                        let showDrawer = state.isLibraryExpanded || !state.commandSearch.isEmpty
                        Text(showDrawer ? "收起 ▴" : "命令库 ▾")
                            .font(.system(size: 11, weight: showDrawer ? .medium : .regular))
                            .foregroundStyle(showDrawer ? theme.accent : theme.textSecondary)
                            .padding(.horizontal, 8)
                            .frame(height: 28)
                            .background(showDrawer ? theme.accentSoft : Color.clear, in: RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                }

                if state.isLibraryExpanded || !state.commandSearch.isEmpty {
                    // Category filter pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(CommandPreset.categories, id: \.self) { cat in
                                let active = state.selectedCategory == cat
                                Button {
                                    state.selectedCategory = cat
                                } label: {
                                    Text(cat)
                                        .font(.system(size: 11, weight: active ? .medium : .regular))
                                        .foregroundStyle(active ? theme.accent : theme.textMuted)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(active ? theme.accentSoft : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // 2-column command cards (single click fills input, double click runs)
                    let presets = state.filteredPresets
                    if presets.isEmpty {
                        Text("未找到匹配的常用命令")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.textMuted)
                            .padding(.vertical, 10)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                                ForEach(presets) { preset in
                                    CommandPresetCard(
                                        preset: preset,
                                        theme: theme,
                                        onFill: { state.fillCommand(preset.command) },
                                        onRun: { state.runCommand(preset.command) }
                                    )
                                }
                            }
                        }
                        .frame(maxHeight: 190)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)

            // Warp-style Output Blocks Feed
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    if state.blocks.isEmpty {
                        VStack(spacing: 6) {
                            Text("在当前目录执行命令")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(theme.textSecondary)
                            Text("点上方「命令库」或直接在底部输入 zsh 命令")
                                .font(.system(size: 11.5))
                                .foregroundStyle(theme.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(state.blocks) { block in
                                CommandBlockCard(
                                    block: block,
                                    theme: theme,
                                    onRerun: { state.runCommand(block.command) },
                                    onStop: { state.stopCommand(block.id) }
                                )
                                .id(block.id)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                    }
                }
                .onChange(of: state.blocks.count) { _, _ in
                    if let last = state.blocks.last {
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            // Bottom Composer + Attached Selection Bar
            VStack(spacing: 6) {
                let selected = state.selectedItems
                if !selected.isEmpty {
                    HStack {
                        let names = selected.prefix(2).map(\.name).joined(separator: ", ")
                        let suffix = selected.count > 2 ? " 等" : ""
                        Text("已选 \(selected.count) 项：\(names)\(suffix)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(theme.accent)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            let fullPath = NSEvent.modifierFlags.contains(.option)
                            state.insertSelectedPaths(fullPath: fullPath)
                        } label: {
                            Text("插入路径 ⌘I")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                        .help("单击插入文件名，按住 Option 插入完整路径")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(theme.accentSoft, in: RoundedRectangle(cornerRadius: 8))
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("zsh · \(state.currentURL.lastPathComponent.isEmpty ? "/" : state.currentURL.lastPathComponent)")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(theme.textMuted)
                        Spacer()
                        Text("↵ 执行 · ↑↓ 历史")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(theme.textMuted)
                    }

                    HStack(spacing: 8) {
                        Text("❯")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.accent)

                        TextField("输入命令…", text: $state.commandInput)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(theme.textPrimary)
                            .focused($isInputFocused)
                            .onSubmit {
                                state.runCurrentCommand()
                            }
                            .onKeyPress(.upArrow) {
                                state.historyPrevious()
                                return .handled
                            }
                            .onKeyPress(.downArrow) {
                                state.historyNext()
                                return .handled
                            }

                        Button {
                            state.runCurrentCommand()
                        } label: {
                            Text("↵")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(theme.accentSoft, in: RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    isInputFocused ? theme.elevated : theme.surfaceComposer,
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isInputFocused ? theme.accentSoft : Color.clear, lineWidth: 2)
                )
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .frame(width: state.cliWidth)
        .background(theme.canvas)
        .onChange(of: state.focusCommandInputTrigger) { _, _ in
            isInputFocused = true
        }
    }
}

private struct CommandPresetCard: View {
    let preset: CommandPreset
    let theme: AppTheme
    let onFill: () -> Void
    let onRun: () -> Void

    private var _isHovered = State(initialValue: false)
    private var _lastTapTime = State(initialValue: 0.0)
    private var isHovered: Bool {
        get { _isHovered.wrappedValue }
        nonmutating set { _isHovered.wrappedValue = newValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(preset.title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
            Text(preset.command)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(theme.textMuted)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isHovered ? theme.pillHover : theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
        .help("单击填入输入框 · 双击直接运行")
        .onHover { isHovered = $0 }
        .onTapGesture {
            let now = Date.timeIntervalSinceReferenceDate
            if (now - _lastTapTime.wrappedValue) <= NSEvent.doubleClickInterval {
                _lastTapTime.wrappedValue = 0
                onRun()
            } else {
                _lastTapTime.wrappedValue = now
                onFill()
            }
        }
    }
}

private struct CommandBlockCard: View {
    let block: CommandBlock
    let theme: AppTheme
    let onRerun: () -> Void
    let onStop: () -> Void

    private var _isHovered = State(initialValue: false)
    private var isHovered: Bool {
        get { _isHovered.wrappedValue }
        nonmutating set { _isHovered.wrappedValue = newValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Text(block.cwdDisplayName)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(theme.textMuted)
                Text(block.command)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer()

                if isHovered && !block.isRunning {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(block.command, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("复制命令")

                    Button(action: onRerun) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("重新运行")
                }

                if block.isRunning {
                    Button("停止", action: onStop)
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(theme.red)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.redSoft, in: Capsule())
                } else {
                    Text(block.formattedDuration)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(theme.textMuted)
                    let ok = (block.exitCode ?? 0) == 0
                    Text(ok ? "0 ✓" : "\(block.exitCode ?? 1) ✗")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(ok ? theme.green : theme.red)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(ok ? theme.greenSoft : theme.redSoft, in: Capsule())
                }
            }

            if !block.output.isEmpty {
                Text(block.output.trimmingCharacters(in: .newlines))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 12))
        .onHover { isHovered = $0 }
    }
}
