import SwiftUI

struct ExploreSearchView: View {
    @ObservedObject private var player = AudioPlayerManager.shared
    @ObservedObject private var theme = MoodThemeManager.shared

    @State private var query = ""
    @State private var selectedCategory: SearchCategory = .songs
    @State private var results: [Track] = []
    @State private var isSearching = false
    @State private var hasSearched = false

    private let discoverPrompts = [
        ("Lo-Fi Beats", "headphones", "#38BDF8"),
        ("Bollywood Hits", "sparkles", "#FB7185"),
        ("Phonks & Bass", "bolt.fill", "#C084FC"),
        ("Acoustic Chill", "guitars.fill", "#34D399"),
        ("Synthwave", "moon.stars.fill", "#22D3EE"),
        ("Workout Energy", "flame.fill", "#FBBF24")
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Explore")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                searchBar
                categoryChips

                if isSearching {
                    HStack {
                        Spacer()
                        ProgressView()
                            .tint(theme.accentColor)
                            .padding(.vertical, 32)
                        Spacer()
                    }
                } else if !results.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(results) { track in
                            TrackRowView(track: track) {
                                player.play(track: track, in: results)
                            }
                        }
                    }
                    .padding(12)
                    .liquidGlass(cornerRadius: 24)
                } else if hasSearched {
                    Text("No results found for \"\(query)\".")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .padding(.top, 20)
                } else {
                    discoverGrid
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 160)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.secondaryText)
            TextField("Songs, artists, lyrics, moods...", text: $query)
                .foregroundStyle(theme.primaryText)
                .submitLabel(.search)
                .onSubmit {
                    Task { await performSearch() }
                }
            if !query.isEmpty {
                Button {
                    query = ""
                    results = []
                    hasSearched = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlass(cornerRadius: 18)
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchCategory.allCases) { category in
                    let isSelected = category == selectedCategory
                    Button {
                        selectedCategory = category
                        if !query.isEmpty {
                            Task { await performSearch() }
                        }
                    } label: {
                        Text(category.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : theme.primaryText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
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

    private var discoverGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Browse Moods & Genres")
                .font(.headline)
                .foregroundStyle(theme.primaryText)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(discoverPrompts, id: \.0) { item in
                    Button {
                        query = item.0
                        Task { await performSearch() }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.1)
                                .font(.title3)
                                .foregroundStyle(Color(hex: item.2))
                            Text(item.0)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(theme.primaryText)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 18)
                    }
                }
            }
        }
    }

    private func performSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        hasSearched = true
        defer { isSearching = false }

        async let saavnResults = JioSaavnService.shared.searchSongs(query: trimmed, limit: 12)
        async let ytResults = try? InnerTubeService.shared.search(query: trimmed, category: selectedCategory)

        let merged = (await saavnResults) + ((await ytResults) ?? [])
        var seen = Set<String>()
        results = merged.filter { track in
            let key = track.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }
}
