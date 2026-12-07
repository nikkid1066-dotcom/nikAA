import SwiftUI

struct NowPlayingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var showEQ = false
    @State private var showMoodSheet = false
    @State private var isDraggingSlider = false
    @State private var dragTime: TimeInterval = 0

    var body: some View {
        ZStack {
            MoodAmbientBackdrop()

            VStack(spacing: 20) {
                topBar

                if showLyrics {
                    SyncedLyricsView()
                        .transition(.opacity)
                } else {
                    artworkSection
                        .transition(.scale.combined(with: .opacity))
                }

                trackInfoSection
                progressSection
                controlsSection
                bottomActionBar
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $showQueue) {
            QueueSheetView()
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showEQ) {
            EqualizerSheetView()
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showMoodSheet) {
            NavigationStack {
                MoodColorPickerView()
                    .background(MoodAmbientBackdrop())
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showMoodSheet = false }
                                .foregroundStyle(theme.accentColor)
                        }
                    }
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(theme.primaryText)
                    .frame(width: 38, height: 38)
                    .liquidGlass(cornerRadius: 19)
            }

            Spacer()

            VStack(spacing: 2) {
                Text("PLAYING ON nikAA")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(theme.secondaryText)
                Text(player.automixEnabled ? "Automix • Lossless UI" : "Standard Playback")
                    .font(.caption2)
                    .foregroundStyle(theme.accentColor)
            }

            Spacer()

            Button { showMoodSheet = true } label: {
                Image(systemName: "paintpalette.fill")
                    .font(.headline)
                    .foregroundStyle(theme.accentColor)
                    .frame(width: 38, height: 38)
                    .liquidGlass(cornerRadius: 19)
            }
        }
    }

    private var artworkSection: some View {
        ArtworkView(url: player.currentTrack?.artworkURL, cornerRadius: 28)
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 330)
            .scaleEffect(player.isPlaying ? 1.0 : 0.92)
            .shadow(color: theme.accentColor.opacity(0.35), radius: 28, x: 0, y: 14)
            .animation(.spring(response: 0.45, dampingFraction: 0.78), value: player.isPlaying)
            .padding(.vertical, 8)
    }

    private var trackInfoSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(player.currentTrack?.title ?? "Nothing Playing")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                Text(player.currentTrack?.artist ?? "Select a song to start")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
            }

            Spacer()

            if let track = player.currentTrack {
                Button {
                    player.toggleLike(track)
                } label: {
                    Image(systemName: player.isLiked(track) ? "heart.fill" : "heart")
                        .font(.title2)
                        .foregroundStyle(player.isLiked(track) ? theme.accentColor : theme.primaryText)
                }
            }
        }
    }

    private var progressSection: some View {
        let displayedTime = isDraggingSlider ? dragTime : player.currentTime
        let total = max(1, player.duration)

        return VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { displayedTime },
                    set: { newVal in
                        isDraggingSlider = true
                        dragTime = newVal
                    }
                ),
                in: 0...total,
                onEditingChanged: { editing in
                    if !editing {
                        player.seek(to: dragTime)
                        isDraggingSlider = false
                    }
                }
            )
            .tint(theme.accentColor)

            HStack {
                Text(formatTime(displayedTime))
                Spacer()
                Text(formatTime(player.duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(theme.secondaryText)
        }
    }

    private var controlsSection: some View {
        HStack(spacing: 26) {
            Button {
                player.isShuffle.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.title3)
                    .foregroundStyle(player.isShuffle ? theme.accentColor : theme.secondaryText)
            }

            Button {
                player.playPrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title)
                    .foregroundStyle(theme.primaryText)
            }

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(theme.accentColor)
                        .frame(width: 72, height: 72)
                        .shadow(color: theme.accentColor.opacity(0.45), radius: 16, x: 0, y: 6)

                    if player.isBuffering {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
            }

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title)
                    .foregroundStyle(theme.primaryText)
            }

            Button {
                player.cycleRepeatMode()
            } label: {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.title3)
                    .foregroundStyle(player.repeatMode == .off ? theme.secondaryText : theme.accentColor)
            }
        }
    }

    private var bottomActionBar: some View {
        HStack(spacing: 14) {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    showLyrics.toggle()
                }
            } label: {
                Label("Lyrics", systemImage: "quote.bubble.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(showLyrics ? theme.accentColor : theme.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .liquidGlass(cornerRadius: 16)
            }

            Button {
                showEQ = true
            } label: {
                Label("15-Band EQ", systemImage: "slider.vertical.3")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .liquidGlass(cornerRadius: 16)
            }

            Button {
                showQueue = true
            } label: {
                Label("Queue", systemImage: "list.bullet")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .liquidGlass(cornerRadius: 16)
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
