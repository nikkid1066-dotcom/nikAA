import AVFoundation
import Foundation
import MediaPlayer
import SwiftUI

struct EQPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let gains: [Float] // 15 bands in dB (-12 to +12)

    static let frequencies: [String] = [
        "25", "40", "63", "100", "160",
        "250", "400", "630", "1k", "1.6k",
        "2.5k", "4k", "6.3k", "10k", "16k"
    ]

    static let presets: [EQPreset] = [
        EQPreset(id: "flat", name: "Flat", gains: Array(repeating: 0, count: 15)),
        EQPreset(id: "bass", name: "Bass Boost", gains: [6, 5.5, 5, 4, 2.5, 1, 0, 0, 0, 0, 0.5, 1, 1.5, 1.5, 1]),
        EQPreset(id: "vocal", name: "Vocal Clarity", gains: [-2, -1.5, -1, 0, 1, 2, 3, 3.5, 4, 3.5, 2.5, 1.5, 0.5, 0, -0.5]),
        EQPreset(id: "vshape", name: "V-Shape", gains: [5, 4.5, 3.5, 2, 0.5, -1, -2, -2, -1, 0.5, 2, 3.5, 4.5, 5, 4]),
        EQPreset(id: "autoeq", name: "AutoEQ Studio", gains: [2.5, 2, 1.5, 0.5, 0, -0.5, 0.5, 1, 1.5, 2, 2.5, 1.5, 0.5, 1.5, 2]),
        EQPreset(id: "latenight", name: "Late Night", gains: [-3, -2, -1, 0.5, 1.5, 2, 2, 1.5, 1, 0.5, 0, -0.5, -1, -1.5, -2])
    ]
}

@MainActor
final class AudioPlayerManager: ObservableObject {
    static let shared = AudioPlayerManager()

    @Published var currentTrack: Track?
    @Published var queue: [Track] = []
    @Published var currentIndex: Int = 0
    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var isShuffle: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var automixEnabled: Bool = true
    @Published var crossfadeSeconds: Double = 4.0

    @Published var lyrics: [LyricLine] = []
    @Published var isLoadingLyrics: Bool = false

    @Published var eqEnabled: Bool = true
    @Published var selectedEQPreset: EQPreset = EQPreset.presets[0]
    @Published var eqBands: [Float] = EQPreset.presets[0].gains

    @Published var likedTracks: [Track] = []
    @Published var recentTracks: [Track] = []
    @Published var errorMessage: String?
    @Published var streamingQuality: AudioQualityTier = .max {
        didSet {
            UserDefaults.standard.set(streamingQuality.rawValue, forKey: "nikaa.streamingQuality")
        }
    }
    @Published var activeQualityLabel: String = "320kbps"
    @Published var losslessAddonURL: String = "" {
        didSet {
            UserDefaults.standard.set(losslessAddonURL, forKey: "nikaa.losslessAddonURL")
        }
    }

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?
    private var pendingCandidates: [ResolvedStream] = []
    private var stallTask: Task<Void, Never>?

    private let likedStorageKey = "nikaa.likedTracks"
    private let recentStorageKey = "nikaa.recentTracks"

    private init() {
        if let savedQ = UserDefaults.standard.string(forKey: "nikaa.streamingQuality"),
           let tier = AudioQualityTier(rawValue: savedQ) {
            self.streamingQuality = tier
            self.activeQualityLabel = tier.shortLabel
        }
        self.losslessAddonURL = UserDefaults.standard.string(forKey: "nikaa.losslessAddonURL") ?? ""
        configureAudioSession()
        configureRemoteCommands()
        loadPersistedLibrary()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Audio session setup failed; playback may still work in foreground
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playNext() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playPrevious() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: posEvent.positionTime) }
            return .success
        }
    }

    func play(track: Track, in queueList: [Track]? = nil) {
        if let queueList, !queueList.isEmpty {
            self.queue = queueList
            self.currentIndex = queueList.firstIndex(of: track) ?? 0
        } else if !queue.contains(track) {
            queue.insert(track, at: 0)
            currentIndex = 0
        } else if let idx = queue.firstIndex(of: track) {
            currentIndex = idx
        }

        startPlaying(track: track)
    }

    private func startPlaying(track: Track) {
        currentTrack = track
        duration = track.durationSeconds
        currentTime = 0
        isBuffering = true
        errorMessage = nil
        recordRecent(track)
        loadLyrics(for: track)
        updateNowPlayingInfo()

        Task {
            if let direct = track.streamURL {
                self.pendingCandidates = []
                self.attachAndPlay(stream: ResolvedStream(url: direct, userAgent: nil))
                return
            }

            if track.id.hasPrefix("local:") {
                if let localURL = track.streamURL {
                    self.pendingCandidates = []
                    self.activeQualityLabel = "Local Lossless"
                    self.attachAndPlay(stream: ResolvedStream(url: localURL, userAgent: nil))
                    return
                }
            }

            if !self.losslessAddonURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let addonStream = await self.resolveFromLosslessAddon(track: track) {
                self.pendingCandidates = []
                self.activeQualityLabel = self.streamingQuality.shortLabel
                self.attachAndPlay(stream: addonStream)
                return
            }

            if track.id.hasPrefix("js:") {
                if let saavnURL = await JioSaavnService.shared.resolveStreamURL(songId: track.id, quality: self.streamingQuality) {
                    self.pendingCandidates = []
                    self.activeQualityLabel = self.streamingQuality == .saver ? "96kbps" : "320kbps"
                    self.attachAndPlay(stream: ResolvedStream(url: saavnURL, userAgent: nil))
                    return
                }
            }

            async let saavnMatch = JioSaavnService.shared.findBestMatchStream(title: track.title, artist: track.artist, quality: self.streamingQuality)
            async let ytCandidates = InnerTubeService.shared.resolveStreamCandidates(videoId: track.id)

            var candidates: [ResolvedStream] = []
            if let saavnURL = await saavnMatch {
                candidates.append(ResolvedStream(url: saavnURL, userAgent: nil))
                self.activeQualityLabel = self.streamingQuality == .saver ? "96kbps" : "320kbps"
            } else {
                self.activeQualityLabel = self.streamingQuality == .saver ? "96kbps" : "256kbps AAC"
            }
            candidates.append(contentsOf: await ytCandidates)

            guard !candidates.isEmpty else {
                self.isBuffering = false
                self.isPlaying = false
                self.errorMessage = "Could not load stream for \(track.title)."
                return
            }

            self.pendingCandidates = Array(candidates.dropFirst())
            self.attachAndPlay(stream: candidates[0])
        }
    }

    private func attachAndPlay(stream: ResolvedStream) {
        cleanupObservers()

        let item = AVPlayerItem(url: stream.url)
        item.preferredForwardBufferDuration = 1.5
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.automaticallyWaitsToMinimizeStalling = true
        self.player = newPlayer

        stallTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.player === newPlayer, newPlayer.timeControlStatus != .playing {
                if !self.pendingCandidates.isEmpty {
                    let next = self.pendingCandidates.removeFirst()
                    self.attachAndPlay(stream: next)
                } else {
                    self.isBuffering = false
                    self.errorMessage = "Stream timed out. Tap to retry or try another track."
                }
            }
        }

        statusObserver = item.observe(\.status, options: [.new]) { [weak self] observedItem, _ in
            Task { @MainActor in
                guard let self else { return }
                switch observedItem.status {
                case .readyToPlay:
                    self.isBuffering = false
                    self.errorMessage = nil
                case .failed:
                    if !self.pendingCandidates.isEmpty {
                        let next = self.pendingCandidates.removeFirst()
                        self.attachAndPlay(stream: next)
                    } else {
                        self.isBuffering = false
                        self.isPlaying = false
                        self.errorMessage = observedItem.error?.localizedDescription ?? "Playback failed for this track."
                    }
                default:
                    break
                }
            }
        }

        let interval = CMTime(seconds: 0.25, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserver = newPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                if let itemDuration = newPlayer.currentItem?.duration.seconds, itemDuration.isFinite, itemDuration > 0 {
                    self.duration = itemDuration
                }
                if newPlayer.timeControlStatus == .playing {
                    self.isBuffering = false
                }
                self.updateNowPlayingInfo()
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleTrackEnded()
            }
        }

        newPlayer.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    private func cleanupObservers() {
        stallTask?.cancel()
        stallTask = nil
        statusObserver?.invalidate()
        statusObserver = nil
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    func setStreamingQuality(_ tier: AudioQualityTier) {
        streamingQuality = tier
        if let currentTrack {
            startPlaying(track: currentTrack)
        } else {
            activeQualityLabel = tier.shortLabel
        }
    }

    private func resolveFromLosslessAddon(track: Track) async -> ResolvedStream? {
        let base = losslessAddonURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard base.hasPrefix("http") else { return nil }
        let q = "\(track.title) \(track.artist)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let endpoints = [
            "\(base)/api/stream?q=\(q)&quality=\(streamingQuality.rawValue)",
            "\(base)/stream?q=\(q)&quality=\(streamingQuality.rawValue)"
        ]
        for raw in endpoints {
            guard let url = URL(string: raw) else { continue }
            var req = URLRequest(url: url)
            req.timeoutInterval = 5
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let streamStr = (json["url"] as? String) ?? (json["streamUrl"] as? String),
               let streamURL = URL(string: streamStr) {
                return ResolvedStream(url: streamURL, userAgent: nil)
            }
        }
        return nil
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlayingInfo()
    }

    func resume() {
        if player == nil, let currentTrack {
            startPlaying(track: currentTrack)
            return
        }
        player?.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, duration > 0 ? duration : time))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player?.seek(to: cmTime)
        currentTime = clamped
        updateNowPlayingInfo()
    }

    func playNext() {
        guard !queue.isEmpty else { return }
        if isShuffle && queue.count > 1 {
            var next = Int.random(in: 0..<queue.count)
            while next == currentIndex {
                next = Int.random(in: 0..<queue.count)
            }
            currentIndex = next
        } else {
            currentIndex = (currentIndex + 1) % queue.count
        }
        startPlaying(track: queue[currentIndex])
    }

    func playPrevious() {
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        guard !queue.isEmpty else { return }
        currentIndex = (currentIndex - 1 + queue.count) % queue.count
        startPlaying(track: queue[currentIndex])
    }

    private func handleTrackEnded() {
        switch repeatMode {
        case .one:
            seek(to: 0)
            resume()
        case .all:
            playNext()
        case .off:
            if currentIndex + 1 < queue.count {
                playNext()
            } else {
                isPlaying = false
                currentTime = 0
            }
        }
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func removeFromQueue(at offsets: IndexSet) {
        queue.remove(atOffsets: offsets)
        if let currentTrack, let newIdx = queue.firstIndex(of: currentTrack) {
            currentIndex = newIdx
        }
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        queue.move(fromOffsets: source, toOffset: destination)
        if let currentTrack, let newIdx = queue.firstIndex(of: currentTrack) {
            currentIndex = newIdx
        }
    }

    func applyEQPreset(_ preset: EQPreset) {
        selectedEQPreset = preset
        eqBands = preset.gains
    }

    func isLiked(_ track: Track) -> Bool {
        likedTracks.contains(where: { $0.id == track.id })
    }

    func toggleLike(_ track: Track) {
        if let idx = likedTracks.firstIndex(where: { $0.id == track.id }) {
            likedTracks.remove(at: idx)
        } else {
            likedTracks.insert(track, at: 0)
        }
        persistLibrary()
    }

    private func recordRecent(_ track: Track) {
        recentTracks.removeAll(where: { $0.id == track.id })
        recentTracks.insert(track, at: 0)
        if recentTracks.count > 30 {
            recentTracks = Array(recentTracks.prefix(30))
        }
        persistLibrary()
    }

    private func loadLyrics(for track: Track) {
        lyrics = []
        isLoadingLyrics = true
        Task {
            let fetched = await LyricsService.shared.fetchLyrics(
                title: track.title,
                artist: track.artist,
                duration: track.durationSeconds
            )
            if self.currentTrack?.id == track.id {
                self.lyrics = fetched
                self.isLoadingLyrics = false
            }
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let album = track.album {
            info[MPMediaItemPropertyAlbumTitle] = album
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func persistLibrary() {
        let encoder = JSONEncoder()
        if let likedData = try? encoder.encode(likedTracks) {
            UserDefaults.standard.set(likedData, forKey: likedStorageKey)
        }
        if let recentData = try? encoder.encode(recentTracks) {
            UserDefaults.standard.set(recentData, forKey: recentStorageKey)
        }
    }

    private func loadPersistedLibrary() {
        let decoder = JSONDecoder()
        if let likedData = UserDefaults.standard.data(forKey: likedStorageKey),
           let decoded = try? decoder.decode([Track].self, from: likedData) {
            likedTracks = decoded
        }
        if let recentData = UserDefaults.standard.data(forKey: recentStorageKey),
           let decoded = try? decoder.decode([Track].self, from: recentData) {
            recentTracks = decoded
        }
    }
}
