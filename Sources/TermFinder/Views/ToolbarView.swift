import SwiftUI

struct ToolbarView: View {
    @Bindable var state: AppState

    var body: some View {
        let theme = state.theme

        HStack(spacing: 10) {
            // Leave breathing room for macOS traffic lights
            Spacer().frame(width: 68)

            // Back & Up navigation
            HStack(spacing: 2) {
                ToolbarIconButton(systemImage: "chevron.left", disabled: state.backStack.isEmpty, theme: theme) {
                    state.goBack()
                }
                ToolbarIconButton(systemImage: "arrow.up", disabled: !state.canGoUp, theme: theme) {
                    state.goUp()
                }
            }

            // Breadcrumbs
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    let crumbs = state.breadcrumbs
                    ForEach(Array(crumbs.enumerated()), id: \.offset) { idx, pair in
                        if idx > 0 {
                            Text("›")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.textMuted)
                        }
                        Button {
                            state.navigate(to: pair.1)
                        } label: {
                            Text(pair.0)
                                .font(.system(size: 12, weight: idx == crumbs.count - 1 ? .medium : .regular))
                                .foregroundStyle(idx == crumbs.count - 1 ? theme.textPrimary : theme.textSecondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
            }
            .frame(maxWidth: 420)
            .background(theme.pill, in: RoundedRectangle(cornerRadius: 8))

            Spacer()

            // Directory filter box
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.textMuted)
                TextField("过滤当前目录…", text: $state.searchFilter)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.textPrimary)
                if !state.searchFilter.isEmpty {
                    Button {
                        state.searchFilter = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .frame(width: 175, height: 28)
            .background(theme.pill, in: RoundedRectangle(cornerRadius: 8))

            // View mode segmented toggle
            HStack(spacing: 2) {
                ForEach(ViewMode.allCases, id: \.self) { mode in
                    Button {
                        state.viewMode = mode
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 12, weight: state.viewMode == mode ? .medium : .regular))
                            .foregroundStyle(state.viewMode == mode ? theme.textPrimary : theme.textSecondary)
                            .padding(.horizontal, 9)
                            .frame(height: 24)
                            .background(
                                state.viewMode == mode ? theme.elevated : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(theme.pill, in: RoundedRectangle(cornerRadius: 8))

            // Light / Dark theme switch
            ToolbarIconButton(
                systemImage: state.isDark ? "sun.max" : "moon",
                disabled: false,
                theme: theme
            ) {
                state.isDark.toggle()
            }

            // Toggle CLI sidebar
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    state.showCLISidebar.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "terminal")
                        .font(.system(size: 11))
                    Text("命令行")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(state.showCLISidebar ? theme.accent : theme.textSecondary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(
                    state.showCLISidebar ? theme.accentSoft : theme.pill,
                    in: RoundedRectangle(cornerRadius: 8)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(theme.canvas)
    }
}

private struct ToolbarIconButton: View {
    let systemImage: String
    let disabled: Bool
    let theme: AppTheme
    let action: () -> Void

    private var _isHovered = State(initialValue: false)
    private var isHovered: Bool {
        get { _isHovered.wrappedValue }
        nonmutating set { _isHovered.wrappedValue = newValue }
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(disabled ? theme.textMuted.opacity(0.45) : theme.textSecondary)
                .frame(width: 28, height: 28)
                .background(isHovered && !disabled ? theme.hover : Color.clear, in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .onHover { isHovered = $0 }
    }
}
