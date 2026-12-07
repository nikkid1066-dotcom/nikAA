import SwiftUI

struct HomeView: View {
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    @State private var quickPicks: [Track] = []
    @State private var trendingTracks: [Track] = []
    @State private var selectedMoodChip: String = "Energize"
    @State private var isLoading = false

    var onOpenMoodPicker: () -> Void

    private let moodChips = ["Energize", "Chill", "Focus", "Workout", "Late Night", "Party"]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                headerSection
                moodChipsRow
                if !player.recentTracks.isEmpty {
                    recentSection
                }
                quickPicksSection
                trendingSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 160)
        }
        .task {
            if quickPicks.isEmpty {
                await loadFeed(for: selectedMoodChip)
            }
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greetingText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.secondaryText)
                Text("nikAA")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)
            }

            Spacer()

            Button(action: onOpenMoodPicker) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(theme.backgroundColor)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(theme.primaryText.opacity(0.6), lineWidth: 1.5))
                    Text("Mood")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.primaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .liquidGlass(cornerRadius: 20)
            }
        }
    }

    private var moodChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(moodChips, id: \.self) { chip in
                    let isSelected = chip == selectedMoodChip
                    Button {
                        selectedMoodChip = chip
                        Task { await loadFeed(for: chip) }
                    } label: {
                        Text(chip)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : theme.primaryText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background {
                                if isSelected {
                                    Capsule().fill(theme.accentColor)
                                } else {
                                    Capsule()
                                        .fill(theme.glassFill)
                                        .overlay(Capsule().stroke(theme.glassStroke, lineWidth: 1))
                                }
                            }
                    }
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Listen Again")
                .font(.title3.weight(.bold))
                .foregroundStyle(theme.primaryText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(player.recentTracks.prefix(10)) { track in
                        Button {
                            player.play(track: track, in: player.recentTracks)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ArtworkView(url: track.artworkURL, cornerRadius: 16)
                                    .frame(width: 132, height: 132)
                                Text(track.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(theme.primaryText)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(theme.secondaryText)
                                    .lineLimit(1)
                            }
                            .frame(width: 132)
                        }
                    }
                }
            }
        }
    }

    private var quickPicksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Quick Picks")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(theme.primaryText)
                Spacer()
                if isLoading {
                    ProgressView()
                        .tint(theme.accentColor)
                }
            }

            VStack(spacing: 10) {
                ForEach(quickPicks.prefix(6)) { track in
                    TrackRowView(track: track) {
                        player.play(track: track, in: quickPicks)
                    }
                }
            }
            .padding(12)
            .liquidGlass(cornerRadius: 24)
        }
    }

    private var trendingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Trending For Your Mood")
                .font(.title3.weight(.bold))
                .foregroundStyle(theme.primaryText)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(trendingTracks.prefix(6)) { track in
                    Button {
                        player.play(track: track, in: trendingTracks)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            ArtworkView(url: track.artworkURL, cornerRadius: 16)
                                .frame(height: 150)
                                .frame(maxWidth: .infinity)
                            Text(track.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(theme.primaryText)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText)
                                .lineLimit(1)
                        }
                        .padding(10)
                        .liquidGlass(cornerRadius: 20)
                    }
                }
            }
        }
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Late night vibes"
        }
    }

    private func loadFeed(for mood: String) async {
        isLoading = true
        defer { isLoading = false }
        async let saavnPicks = JioSaavnService.shared.searchSongs(query: "\(mood) hits", limit: 10)
        async let ytPicks = try? InnerTubeService.shared.search(query: "\(mood) music hits", category: .songs)
        async let saavnTrending = JioSaavnService.shared.searchSongs(query: "top \(mood) songs 2026", limit: 12)
        async let ytTrending = try? InnerTubeService.shared.search(query: "trending \(mood) songs", category: .songs)

        let combinedPicks = (await saavnPicks) + ((await ytPicks) ?? [])
        let uniquePicks = deduplicate(combinedPicks)
        quickPicks = uniquePicks

        let usedTitles = Set(uniquePicks.map { normalize($0.title) })
        let combinedTrending = (await saavnTrending) + ((await ytTrending) ?? [])
        trendingTracks = deduplicate(combinedTrending).filter { !usedTitles.contains(normalize($0.title)) }
    }

    private func deduplicate(_ tracks: [Track]) -> [Track] {
        var seen = Set<String>()
        var unique: [Track] = []
        for track in tracks {
            let key = normalize(track.title)
            if !seen.contains(key) {
                seen.insert(key)
                unique.append(track)
            }
        }
        return unique
    }

    private func normalize(_ text: String) -> String {
        text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct TrackRowView: View {
    let track: Track
    let onTap: () -> Void

    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ArtworkView(url: track.artworkURL, cornerRadius: 10)
                    .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.currentTrack?.id == track.id ? theme.accentColor : theme.primaryText)
                        .lineLimit(1)
                    Text("\(track.artist) • \(track.formattedDuration)")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    player.toggleLike(track)
                } label: {
                    Image(systemName: player.isLiked(track) ? "heart.fill" : "heart")
                        .font(.subheadline)
                        .foregroundStyle(player.isLiked(track) ? theme.accentColor : theme.secondaryText)
                }
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
