import SwiftUI

struct LibraryView: View {
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    @State private var selectedSegment = 0

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Library")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                HStack(spacing: 12) {
                    statCard(title: "Liked", count: player.likedTracks.count, icon: "heart.fill")
                    statCard(title: "Recent", count: player.recentTracks.count, icon: "clock.fill")
                    statCard(title: "Queue", count: player.queue.count, icon: "list.bullet")
                }

                Picker("Library Section", selection: $selectedSegment) {
                    Text("Liked Songs").tag(0)
                    Text("History").tag(1)
                }
                .pickerStyle(.segmented)

                let tracks = selectedSegment == 0 ? player.likedTracks : player.recentTracks
                if tracks.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: selectedSegment == 0 ? "heart.slash" : "music.note.list")
                            .font(.largeTitle)
                            .foregroundStyle(theme.secondaryText)
                        Text(selectedSegment == 0 ? "No liked songs yet" : "No listening history yet")
                            .font(.headline)
                            .foregroundStyle(theme.primaryText)
                        Text("Tap the heart on any track in nikAA to save it here.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .liquidGlass(cornerRadius: 24)
                } else {
                    VStack(spacing: 10) {
                        ForEach(tracks) { track in
                            TrackRowView(track: track) {
                                player.play(track: track, in: tracks)
                            }
                        }
                    }
                    .padding(12)
                    .liquidGlass(cornerRadius: 24)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 160)
        }
    }

    private func statCard(title: String, count: Int, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(theme.accentColor)
            Text("\(count)")
                .font(.title2.weight(.bold))
                .foregroundStyle(theme.primaryText)
            Text(title)
                .font(.caption)
                .foregroundStyle(theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .liquidGlass(cornerRadius: 18)
    }
}
