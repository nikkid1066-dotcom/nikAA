import Foundation

struct Track: Identifiable, Codable, Equatable, Hashable {
    let id: String // YouTube videoId
    let title: String
    let artist: String
    let album: String?
    let durationSeconds: TimeInterval
    let artworkURL: URL?
    let streamURL: URL?
    var isExplicit: Bool = false

    var formattedDuration: String {
        let total = Int(max(0, durationSeconds))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct PlaylistSummary: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let artworkURL: URL?
    var tracks: [Track] = []
}

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let timestamp: TimeInterval
    let text: String
}

enum SearchCategory: String, CaseIterable, Identifiable {
    case all = "All"
    case songs = "Songs"
    case videos = "Videos"
    case albums = "Albums"
    case artists = "Artists"
    case playlists = "Playlists"

    var id: String { rawValue }
}

enum RepeatMode: String, CaseIterable, Codable {
    case off
    case all
    case one
}

enum AppTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case explore = "Explore"
    case library = "Library"
    case settings = "Mood"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .explore: return "magnifyingglass"
        case .library: return "square.stack.fill"
        case .settings: return "paintpalette.fill"
        }
    }
}
