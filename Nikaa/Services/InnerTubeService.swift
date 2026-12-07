import Foundation

actor InnerTubeService {
    static let shared = InnerTubeService()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    private let searchEndpoint = URL(string: "https://music.youtube.com/youtubei/v1/search?prettyPrint=false")!
    private let playerEndpoint = URL(string: "https://music.youtube.com/youtubei/v1/player?prettyPrint=false")!

    private var webRemixContext: [String: Any] {
        [
            "client": [
                "clientName": "WEB_REMIX",
                "clientVersion": "1.20241127.01.00",
                "hl": "en",
                "gl": "US"
            ]
        ]
    }

    private var iosClientContext: [String: Any] {
        [
            "client": [
                "clientName": "IOS",
                "clientVersion": "19.45.4",
                "deviceMake": "Apple",
                "deviceModel": "iPhone16,2",
                "osName": "iOS",
                "osVersion": "18.0",
                "hl": "en",
                "gl": "US"
            ]
        ]
    }

    func search(query: String, category: SearchCategory = .songs) async throws -> [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var body: [String: Any] = [
            "context": webRemixContext,
            "query": trimmed
        ]
        if category == .songs {
            body["params"] = "EgWKAQIIAWoMEAMQBBAJEAoQBRAV"
        } else if category == .videos {
            body["params"] = "EgWKAQIQAWoMEAMQBBAJEAoQBRAV"
        }

        var request = URLRequest(url: searchEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("https://music.youtube.com", forHTTPHeaderField: "Origin")
        request.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await session.data(for: request)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        return parseSearchTracks(from: root)
    }

    func resolveStreamURL(videoId: String) async throws -> URL? {
        let body: [String: Any] = [
            "context": iosClientContext,
            "videoId": videoId,
            "contentCheckOk": true,
            "racyCheckOk": true
        ]

        var request = URLRequest(url: playerEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("com.google.ios.youtube/19.45.4 (iPhone16,2; U; CPU iOS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await session.data(for: request)
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let streamingData = root["streamingData"] as? [String: Any]
        else {
            return nil
        }

        if let hlsString = streamingData["hlsManifestUrl"] as? String, let hlsURL = URL(string: hlsString) {
            return hlsURL
        }

        let adaptive = streamingData["adaptiveFormats"] as? [[String: Any]] ?? []
        let audioFormats = adaptive
            .filter { ($0["mimeType"] as? String)?.hasPrefix("audio/mp4") == true }
            .sorted { ($0["bitrate"] as? Int ?? 0) > ($1["bitrate"] as? Int ?? 0) }

        if let best = audioFormats.first, let urlStr = best["url"] as? String {
            return URL(string: urlStr)
        }

        let formats = streamingData["formats"] as? [[String: Any]] ?? []
        if let fallback = formats.first, let urlStr = fallback["url"] as? String {
            return URL(string: urlStr)
        }

        return nil
    }

    private func parseSearchTracks(from root: [String: Any]) -> [Track] {
        var results: [Track] = []
        var seenIds = Set<String>()

        func walk(_ node: Any) {
            if let dict = node as? [String: Any] {
                if let renderer = dict["musicResponsiveListItemRenderer"] as? [String: Any],
                   let track = parseListItemRenderer(renderer),
                   !seenIds.contains(track.id) {
                    seenIds.insert(track.id)
                    results.append(track)
                    return
                }
                for value in dict.values {
                    walk(value)
                }
            } else if let array = node as? [Any] {
                for item in array {
                    walk(item)
                }
            }
        }

        walk(root)
        return results
    }

    private func parseListItemRenderer(_ renderer: [String: Any]) -> Track? {
        guard let videoId = extractVideoId(from: renderer) else { return nil }

        let flexColumns = renderer["flexColumns"] as? [[String: Any]] ?? []
        let title = extractText(fromColumn: flexColumns.first) ?? "Unknown Title"
        let subtitleParts = extractRuns(fromColumn: flexColumns.dropFirst().first)
        let artist = subtitleParts.first(where: { !$0.contains("•") && !$0.contains(":") && !$0.isEmpty }) ?? "Unknown Artist"
        let durationText = subtitleParts.last(where: { $0.contains(":") }) ?? "3:30"
        let durationSeconds = parseDuration(durationText)

        let thumbnails = (((renderer["thumbnail"] as? [String: Any])?["musicThumbnailRenderer"] as? [String: Any])?["thumbnail"] as? [String: Any])?["thumbnails"] as? [[String: Any]] ?? []
        let artworkString = (thumbnails.last?["url"] as? String)?.replacingOccurrences(of: "w60-h60", with: "w544-h544")
            .replacingOccurrences(of: "w120-h120", with: "w544-h544")

        return Track(
            id: videoId,
            title: title,
            artist: artist,
            album: nil,
            durationSeconds: durationSeconds,
            artworkURL: artworkString.flatMap { URL(string: $0) },
            streamURL: nil
        )
    }

    private func extractVideoId(from renderer: [String: Any]) -> String? {
        if let playlistItemData = renderer["playlistItemData"] as? [String: Any],
           let videoId = playlistItemData["videoId"] as? String {
            return videoId
        }
        if let nav = renderer["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchEndpoint"] as? [String: Any],
           let videoId = watch["videoId"] as? String {
            return videoId
        }
        if let overlay = renderer["overlay"] as? [String: Any],
           let thumbOverlay = overlay["musicItemThumbnailOverlayRenderer"] as? [String: Any],
           let content = thumbOverlay["content"] as? [String: Any],
           let playBtn = content["musicPlayButtonRenderer"] as? [String: Any],
           let nav = playBtn["playNavigationEndpoint"] as? [String: Any],
           let watch = nav["watchEndpoint"] as? [String: Any],
           let videoId = watch["videoId"] as? String {
            return videoId
        }
        return nil
    }

    private func extractText(fromColumn column: [String: Any]?) -> String? {
        extractRuns(fromColumn: column).joined()
    }

    private func extractRuns(fromColumn column: [String: Any]?) -> [String] {
        guard
            let column,
            let renderer = column["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
            let textObj = renderer["text"] as? [String: Any],
            let runs = textObj["runs"] as? [[String: Any]]
        else { return [] }
        return runs.compactMap { $0["text"] as? String }
    }

    private func parseDuration(_ text: String) -> TimeInterval {
        let parts = text.split(separator: ":").compactMap { Double($0) }
        switch parts.count {
        case 2: return parts[0] * 60 + parts[1]
        case 3: return parts[0] * 3600 + parts[1] * 60 + parts[2]
        default: return 210
        }
    }
}
