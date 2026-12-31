import SwiftUI

struct LeftSidebarView: View {
    @Bindable var state: AppState

    var body: some View {
        let theme = state.theme

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                sidebarSection(title: "个人收藏", places: state.favorites, theme: theme)
                sidebarSection(title: "常用目录", places: state.quickPlaces, theme: theme)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .frame(width: 176)
        .background(theme.canvas)
    }

    @ViewBuilder
    private func sidebarSection(title: String, places: [SidebarPlace], theme: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.textMuted)
                .padding(.horizontal, 10)
                .padding(.bottom, 4)

            ForEach(places) { place in
                SidebarRow(
                    place: place,
                    isActive: state.currentURL.standardizedFileURL == place.url.standardizedFileURL,
                    theme: theme
                ) {
                    state.navigate(to: place.url)
                }
            }
        }
    }
}

private struct SidebarRow: View {
    let place: SidebarPlace
    let isActive: Bool
    let theme: AppTheme
    let action: () -> Void

    private var _isHovered = State(initialValue: false)
    private var isHovered: Bool {
        get { _isHovered.wrappedValue }
        nonmutating set { _isHovered.wrappedValue = newValue }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: place.systemImage)
                    .font(.system(size: 12.5))
                    .foregroundStyle(isActive ? theme.accent : theme.textSecondary)
                    .frame(width: 16)
                Text(place.title)
                    .font(.system(size: 13, weight: isActive ? .medium : .regular))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                isActive ? theme.selected : (isHovered ? theme.hover : Color.clear),
                in: RoundedRectangle(cornerRadius: 8)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
