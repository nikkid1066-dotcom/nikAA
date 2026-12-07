import SwiftUI

struct MiniPlayerView: View {
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    var onExpand: () -> Void

    var body: some View {
        if let track = player.currentTrack {
            Button(action: onExpand) {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        ArtworkView(url: track.artworkURL, cornerRadius: 10)
                            .frame(width: 44, height: 44)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(theme.primaryText)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText)
                                .lineLimit(1)
                        }

                        Spacer()

                        if player.isBuffering {
                            ProgressView()
                                .tint(theme.accentColor)
                                .padding(.trailing, 6)
                        } else {
                            Button {
                                player.togglePlayPause()
                            } label: {
                                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.title3)
                                    .foregroundStyle(theme.primaryText)
                                    .frame(width: 36, height: 36)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            player.playNext()
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.body)
                                .foregroundStyle(theme.primaryText)
                                .frame(width: 32, height: 36)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)

                    GeometryReader { geo in
                        let progress = player.duration > 0 ? min(1, max(0, player.currentTime / player.duration)) : 0
                        Rectangle()
                            .fill(theme.accentColor)
                            .frame(width: geo.size.width * progress, height: 2.5)
                    }
                    .frame(height: 2.5)
                }
                .liquidGlass(cornerRadius: 20)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
        }
    }
}
