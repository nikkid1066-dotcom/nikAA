import SwiftUI

struct MainTabView: View {
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    @State private var selectedTab: AppTab = .home
    @State private var showNowPlaying = false

    var body: some View {
        ZStack(alignment: .bottom) {
            MoodAmbientBackdrop()

            Group {
                switch selectedTab {
                case .home:
                    HomeView {
                        withAnimation(.spring(response: 0.35)) {
                            selectedTab = .settings
                        }
                    }
                case .explore:
                    ExploreSearchView()
                case .library:
                    LibraryView()
                case .settings:
                    MoodColorPickerView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 10) {
                if let error = player.errorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            player.errorMessage = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .liquidGlass(cornerRadius: 16)
                    .padding(.horizontal, 14)
                }

                MiniPlayerView {
                    showNowPlaying = true
                }

                floatingTabBar
            }
            .padding(.bottom, 8)
        }
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView()
        }
    }

    private var floatingTabBar: some View {
        HStack(spacing: 6) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = tab == selectedTab
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(isSelected ? theme.accentColor : theme.secondaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(theme.accentColor.opacity(0.16))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .liquidGlass(cornerRadius: 26)
        .padding(.horizontal, 16)
    }
}
