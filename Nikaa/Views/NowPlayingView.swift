import SwiftUI

struct NowPlayingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var showEQ = false
    @State private var showMoodSheet = false
    @State private var showQualitySheet = false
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
        .sheet(isPresented: $showQualitySheet) {
            StreamingQualitySheetView()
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
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                Button {
                    player.playPrevious()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.title3)
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 54, height: 54)
                        .liquidGlass(cornerRadius: 27)
                }

                Button {
                    player.togglePlayPause()
                } label: {
                    HStack(spacing: 10) {
                        if player.isBuffering {
                            ProgressView().tint(theme.primaryText)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title3.weight(.bold))
                        }
                        Text(player.isPlaying ? "Pause" : "Play")
                            .font(.headline.weight(.bold))
                    }
                    .foregroundStyle(theme.primaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .liquidGlass(cornerRadius: 29)
                }

                Button {
                    player.playNext()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.title3)
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 54, height: 54)
                        .liquidGlass(cornerRadius: 27)
                }
            }

            HStack(spacing: 10) {
                Button {
                    player.isShuffle.toggle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.isShuffle ? theme.accentColor : theme.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .liquidGlass(cornerRadius: 22)
                }

                Button {
                    showQualitySheet = true
                } label: {
                    HStack(spacing: 6) {
                        Text("HQ")
                            .font(.system(size: 10, weight: .heavy))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(theme.primaryText, in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(theme.backgroundColor)
                        Text(player.activeQualityLabel)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.primaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .padding(.horizontal, 12)
                    .liquidGlass(cornerRadius: 22)
                }

                Button {
                    player.cycleRepeatMode()
                } label: {
                    Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.repeatMode == .off ? theme.primaryText : theme.accentColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .liquidGlass(cornerRadius: 22)
                }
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

struct StreamingQualitySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some View {
        NavigationStack {
            ZStack {
                MoodAmbientBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            Text("HQ")
                                .font(.caption.weight(.heavy))
                                .frame(width: 40, height: 40)
                                .background(theme.accentColor.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(theme.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Streaming Quality")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(theme.primaryText)
                                Text("Select preferred audio resolution & bit depth")
                                    .font(.caption)
                                    .foregroundStyle(theme.secondaryText)
                            }
                        }

                        Text("Lossless streams provide bit-exact studio quality (FLAC/MP3). If your chosen quality is unavailable, nikAA automatically streams the highest available tier.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)

                        ForEach(AudioQualityTier.allCases) { tier in
                            let selected = player.streamingQuality == tier
                            Button {
                                player.setStreamingQuality(tier)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text(tier.title)
                                                .font(.headline)
                                                .foregroundStyle(theme.primaryText)
                                            Text(tier.badge)
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 3)
                                                .background(theme.glassFill, in: RoundedRectangle(cornerRadius: 6))
                                                .foregroundStyle(theme.primaryText)
                                        }
                                        Text(tier.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(theme.secondaryText)
                                    }
                                    Spacer()
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(theme.accentColor)
                                    }
                                }
                                .padding(14)
                                .liquidGlass(cornerRadius: 18)
                                .overlay {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .stroke(theme.accentColor, lineWidth: 1.5)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(theme.accentColor)
                }
            }
        }
    }
}
