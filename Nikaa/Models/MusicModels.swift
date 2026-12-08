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

enum AudioQualityTier: String, CaseIterable, Identifiable, Codable {
    case atmos
    case max
    case hires
    case cd
    case standard
    case saver

    var id: String { rawValue }

    var title: String {
        switch self {
        case .atmos: return "Dolby Atmos"
        case .max: return "Max Quality"
        case .hires: return "Hi-Res Audio"
        case .cd: return "CD Lossless"
        case .standard: return "Standard Quality"
        case .saver: return "Data Saver"
        }
    }

    var badge: String {
        switch self {
        case .atmos: return "ATMOS"
        case .max: return "24-BIT / 192k"
        case .hires: return "24-BIT / 96k"
        case .cd: return "16-BIT / 44.1k"
        case .standard: return "320 kbps"
        case .saver: return "96 kbps"
        }
    }

    var subtitle: String {
        switch self {
        case .atmos: return "Spatial Immersive Audio • Master Audio"
        case .max: return "Up to 24-bit / 192 kHz • Lossless Studio FLAC"
        case .hires: return "24-bit / 96 kHz • Lossless Studio FLAC"
        case .cd: return "16-bit / 44.1 kHz • Lossless CD FLAC"
        case .standard: return "320 kbps • MP3 / AAC"
        case .saver: return "96 kbps • High Efficiency AAC"
        }
    }

    var shortLabel: String {
        switch self {
        case .atmos: return "ATMOS"
        case .max: return "24/192kHz"
        case .hires: return "24/96kHz"
        case .cd: return "16/44.1kHz"
        case .standard: return "320kbps"
        case .saver: return "96kbps"
        }
    }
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
