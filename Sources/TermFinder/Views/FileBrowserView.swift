import AppKit
import SwiftUI

struct FileBrowserView: View {
    @Bindable var state: AppState

    private let gridColumns = [
        GridItem(.adaptive(minimum: 98, maximum: 118), spacing: 8)
    ]

    var body: some View {
        let theme = state.theme
        let normal = state.normalItems
        let hidden = state.hiddenItems

        VStack(spacing: 0) {
            if state.viewMode == .list {
                HStack(spacing: 8) {
                    Text("名称").frame(maxWidth: .infinity, alignment: .leading)
                    Text("修改时间").frame(width: 116, alignment: .leading)
                    Text("大小").frame(width: 72, alignment: .trailing)
                    Text("类型").frame(width: 82, alignment: .leading)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(theme.textMuted)
                .padding(.horizontal, 18)
                .padding(.vertical, 6)
            }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 6) {
                    if normal.isEmpty && hidden.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "folder")
                                .font(.system(size: 26))
                                .foregroundStyle(theme.textMuted)
                            Text("此目录为空")
                                .font(.system(size: 12.5))
                                .foregroundStyle(theme.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    } else {
                        itemsSection(normal, theme: theme)

                        if !hidden.isEmpty {
                            hiddenDivider(count: hidden.count, theme: theme)
                            if state.showHiddenSection {
                                itemsSection(hidden, theme: theme)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
        }
        .background(theme.canvas)
    }

    @ViewBuilder
    private func itemsSection(_ items: [FileItem], theme: AppTheme) -> some View {
        if state.viewMode == .list {
            LazyVStack(spacing: 2) {
                ForEach(items) { item in
                    FileListRow(
                        item: item,
                        isSelected: state.selectedIDs.contains(item.id),
                        theme: theme,
                        onSelect: { handleClick(item) },
                        onOpen: { state.openItem(item) }
                    )
                }
            }
        } else {
            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(items) { item in
                    FileGridCard(
                        item: item,
                        isSelected: state.selectedIDs.contains(item.id),
                        theme: theme,
                        onSelect: { handleClick(item) },
                        onOpen: { state.openItem(item) }
                    )
                }
            }
        }
    }

    private func hiddenDivider(count: Int, theme: AppTheme) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.14)) {
                state.showHiddenSection.toggle()
            }
        } label: {
            HStack(spacing: 10) {
                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)
                Text("隐藏文件 · \(count) \(state.showHiddenSection ? "▾" : "▸")")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.textMuted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(theme.pill, in: Capsule())
                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func handleClick(_ item: FileItem) {
        let flags = NSEvent.modifierFlags
        let multi = flags.contains(.command) || flags.contains(.shift)
        state.selectItem(item, multi: multi)
    }
}

private struct FileListRow: View {
    let item: FileItem
    let isSelected: Bool
    let theme: AppTheme
    let onSelect: () -> Void
    let onOpen: () -> Void

    private var _isHovered = State(initialValue: false)
    private var isHovered: Bool {
        get { _isHovered.wrappedValue }
        nonmutating set { _isHovered.wrappedValue = newValue }
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 9) {
                Image(nsImage: item.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 19, height: 19)
                Text(item.name)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if item.isHidden {
                    Text("隐藏")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(theme.textMuted)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(theme.pill, in: RoundedRectangle(cornerRadius: 4))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(item.formattedDate)
                .font(.system(size: 12))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 116, alignment: .leading)
                .lineLimit(1)

            Text(item.formattedSize)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 72, alignment: .trailing)
                .lineLimit(1)

            Text(item.kindDescription)
                .font(.system(size: 12))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 82, alignment: .leading)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            isSelected ? theme.selected : (isHovered ? theme.hover : Color.clear),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .onTapGesture(count: 1) { onSelect() }
    }
}

private struct FileGridCard: View {
    let item: FileItem
    let isSelected: Bool
    let theme: AppTheme
    let onSelect: () -> Void
    let onOpen: () -> Void

    private var _isHovered = State(initialValue: false)
    private var isHovered: Bool {
        get { _isHovered.wrappedValue }
        nonmutating set { _isHovered.wrappedValue = newValue }
    }

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: item.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 44, height: 44)
            Text(item.name)
                .font(.system(size: 12))
                .foregroundStyle(theme.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .background(
            isSelected ? theme.selected : (isHovered ? theme.hover : Color.clear),
            in: RoundedRectangle(cornerRadius: 10)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .onTapGesture(count: 1) { onSelect() }
    }
}
