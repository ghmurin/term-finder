import SwiftUI

struct VisualDockView: View {
    @Bindable var state: AppState

    var body: some View {
        let theme = state.theme

        VStack(spacing: 0) {
            // Subtle header
            HStack {
                Text("目录透视 · 空间占用 & 文件预览")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.textMuted)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        state.dockCollapsed.toggle()
                    }
                } label: {
                    Text(state.dockCollapsed ? "展开 ▴" : "收起 ▾")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .frame(height: 28)

            if !state.dockCollapsed {
                HStack(spacing: 14) {
                    storageCard(theme: theme)
                        .frame(maxWidth: .infinity)
                    previewCard(theme: theme)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .padding(.top, 2)
            }
        }
        .frame(height: state.dockCollapsed ? 30 : state.dockHeight)
        .background(theme.canvas)
    }

    // MARK: - Storage Card

    @ViewBuilder
    private func storageCard(theme: AppTheme) -> some View {
        let topEntries = Array(state.storageEntries.prefix(5))
        let total = max(Int64(1), state.totalStorageBytes)
        let hasActive = topEntries.contains { state.selectedIDs.contains($0.id) }

        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("空间占用分布")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                Text(state.isAnalyzingStorage ? "统计中…" : "共 \(ByteCountFormatter.string(fromByteCount: state.totalStorageBytes, countStyle: .file))")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.textMuted)
            }

            // Segmented capsule bar (zero black outline; dims non-selected softly)
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(Array(topEntries.enumerated()), id: \.element.id) { idx, entry in
                        let fraction = max(0.03, Double(entry.bytes) / Double(total))
                        let isSel = state.selectedIDs.contains(entry.id)
                        RoundedRectangle(cornerRadius: 99)
                            .fill(theme.storagePalette[idx % theme.storagePalette.count])
                            .opacity(hasActive && !isSel ? 0.36 : 1.0)
                            .frame(width: max(6, (geo.size.width - CGFloat(max(0, topEntries.count - 1)) * 2) * fraction))
                            .onTapGesture {
                                state.selectByURL(entry.url)
                            }
                    }
                }
            }
            .frame(height: 8)
            .background(theme.pill, in: Capsule())

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(Array(topEntries.enumerated()), id: \.element.id) { idx, entry in
                        let pct = Double(entry.bytes) / Double(total) * 100.0
                        let pctText = pct >= 1 ? "\(Int(pct.rounded()))%" : "<1%"
                        let isSel = state.selectedIDs.contains(entry.id)

                        HStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(theme.storagePalette[idx % theme.storagePalette.count])
                                .frame(width: 8, height: 8)
                            Text(entry.name)
                                .font(.system(size: 11.5))
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Text(entry.formattedSize)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(theme.textSecondary)
                            Text(pctText)
                                .font(.system(size: 10.5))
                                .foregroundStyle(theme.textMuted)
                                .frame(width: 32, alignment: .trailing)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(isSel ? theme.selected : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            state.selectByURL(entry.url)
                        }
                    }
                }
            }
        }
        .padding(13)
        .background(theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Selected File Preview Card

    @ViewBuilder
    private func previewCard(theme: AppTheme) -> some View {
        let selected = state.selectedItems

        VStack(alignment: .leading, spacing: 9) {
            if selected.isEmpty {
                HStack {
                    Text("文件预览")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                }
                Spacer()
                Text("点选任意文件或左侧空间色块，在此查看实时预览")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else if selected.count > 1 {
                multiSelectPreview(items: selected, theme: theme)
            } else if let single = selected.first {
                singleFilePreview(item: single, data: state.previewData, theme: theme)
            }
        }
        .padding(13)
        .background(theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func multiSelectPreview(items: [FileItem], theme: AppTheme) -> some View {
        let totalSize = items.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let escapedNames = items.map { ShellQuote.escape($0.name) }.joined(separator: " ")

        HStack {
            Text("已多选 \(items.count) 个项目")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Spacer()
            Text("合计 \(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))")
                .font(.system(size: 11))
                .foregroundStyle(theme.textMuted)
        }

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(items.prefix(6)) { item in
                    HStack {
                        Text(item.name)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                        Spacer()
                        Text(item.formattedSize)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(theme.textMuted)
                    }
                }
            }
            .padding(8)
        }
        .background(theme.pill, in: RoundedRectangle(cornerRadius: 8))

        HStack(spacing: 6) {
            smartActionButton("打包为 ZIP", isPrimary: true, theme: theme) {
                state.fillCommand("zip -r bundle.zip \(escapedNames)")
            }
            smartActionButton("批量删除", isPrimary: false, theme: theme) {
                state.fillCommand("rm -i \(escapedNames)")
            }
            Spacer()
        }
    }

    @ViewBuilder
    private func singleFilePreview(item: FileItem, data: FilePreviewData?, theme: AppTheme) -> some View {
        HStack(spacing: 6) {
            Image(nsImage: item.icon)
                .resizable()
                .frame(width: 16, height: 16)
            Text(item.name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Text("\(item.kindDescription) · \(item.formattedSize)")
                .font(.system(size: 11))
                .foregroundStyle(theme.textMuted)
                .lineLimit(1)
        }

        if let thumb = data?.thumbnail {
            HStack(alignment: .top, spacing: 12) {
                Image(nsImage: thumb)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 132, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 9))

                VStack(alignment: .leading, spacing: 8) {
                    if let meta = data?.metadata, !meta.isEmpty {
                        FlowLayout(spacing: 10) {
                            ForEach(Array(meta.enumerated()), id: \.offset) { _, pair in
                                HStack(spacing: 4) {
                                    Text(pair.0)
                                        .font(.system(size: 11))
                                        .foregroundStyle(theme.textMuted)
                                    Text(pair.1)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(theme.textPrimary)
                                }
                            }
                        }
                    }
                    Spacer(minLength: 2)
                    actionButtonsRow(actions: data?.smartActions ?? [], includeQuickLook: true, theme: theme)
                }
            }
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                Text(data?.textSnippet ?? "加载预览中…")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(9)
            }
            .background(theme.pill, in: RoundedRectangle(cornerRadius: 8))

            actionButtonsRow(actions: data?.smartActions ?? [], includeQuickLook: !item.isDirectory, theme: theme)
        }
    }

    @ViewBuilder
    private func actionButtonsRow(actions: [SmartFileAction], includeQuickLook: Bool, theme: AppTheme) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(actions) { action in
                smartActionButton(action.title, isPrimary: action.isPrimary, theme: theme) {
                    state.showCLISidebar = true
                    state.fillCommand(action.command)
                }
            }
            if includeQuickLook {
                smartActionButton("大窗预览", isPrimary: false, theme: theme) {
                    state.triggerQuickLook()
                }
            }
        }
    }

    private func smartActionButton(_ title: String, isPrimary: Bool, theme: AppTheme, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: isPrimary ? .medium : .regular))
                .foregroundStyle(isPrimary ? theme.accent : theme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    isPrimary ? theme.accentSoft : theme.pill,
                    in: RoundedRectangle(cornerRadius: 6)
                )
        }
        .buttonStyle(.plain)
    }
}

/// Lightweight wrapping layout for tags & smart action buttons
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
