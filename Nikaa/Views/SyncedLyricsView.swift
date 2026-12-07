import SwiftUI

struct SyncedLyricsView: View {
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                if player.isLoadingLyrics {
                    VStack(spacing: 12) {
                        ProgressView().tint(theme.accentColor)
                        Text("Fetching synced lyrics...")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 100)
                } else if player.lyrics.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "text.quote")
                            .font(.largeTitle)
                            .foregroundStyle(theme.secondaryText)
                        Text("No synced lyrics available")
                            .font(.headline)
                            .foregroundStyle(theme.primaryText)
                        Text("Tap any line when available to jump to that moment.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 100)
                } else {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(player.lyrics) { line in
                            let isActive = activeLine?.id == line.id
                            Button {
                                player.seek(to: line.timestamp)
                            } label: {
                                Text(line.text)
                                    .font(.system(size: isActive ? 24 : 19, weight: isActive ? .bold : .semibold, design: .rounded))
                                    .foregroundStyle(isActive ? theme.primaryText : theme.secondaryText.opacity(0.65))
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
                                    .animation(.easeOut(duration: 0.2), value: isActive)
                            }
                            .id(line.id)
                        }
                    }
                    .padding(.vertical, 24)
                }
            }
            .padding(.horizontal, 16)
            .liquidGlass(cornerRadius: 26)
            .onChange(of: activeLine?.id) { _, newId in
                guard let newId else { return }
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo(newId, anchor: .center)
                }
            }
        }
        .frame(maxHeight: 350)
    }

    private var activeLine: LyricLine? {
        player.lyrics.last(where: { $0.timestamp <= player.currentTime + 0.25 })
    }
}
