import Foundation

struct ResolvedStream {
    let url: URL
    let userAgent: String?
}

actor InnerTubeService {
    static let shared = InnerTubeService()

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 12
        return URLSession(configuration: config)
    }()

    private let searchEndpoint = URL(string: "https://music.youtube.com/youtubei/v1/search?prettyPrint=false")!
    private let youtubePlayerEndpoint = URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!
    private let visitorIdEndpoint = URL(string: "https://www.youtube.com/youtubei/v1/visitor_id?prettyPrint=false")!
    private var cachedVisitorData: String?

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

        if let rc = root["responseContext"] as? [String: Any],
           let vd = rc["visitorData"] as? String, !vd.isEmpty {
            cachedVisitorData = vd
        }

        return parseSearchTracks(from: root)
    }

    private func ensureVisitorData() async -> String? {
        if let cachedVisitorData, !cachedVisitorData.isEmpty {
            return cachedVisitorData
        }
        let body: [String: Any] = ["context": webRemixContext]
        var request = URLRequest(url: visitorIdEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        if let (data, _) = try? await session.data(for: request),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let rc = root["responseContext"] as? [String: Any],
           let vd = rc["visitorData"] as? String, !vd.isEmpty {
            cachedVisitorData = vd
            return vd
        }
        return nil
    }

    func resolveStreamCandidates(videoId: String) async -> [ResolvedStream] {
        var candidates: [ResolvedStream] = []
        let vd = await ensureVisitorData()

        // 1. Neva VISIONOS client with visitorData (returns direct AAC/MP4 & HLS)
        if let visionStreams = await fetchInnerTubeStreams(
            videoId: videoId,
            clientName: "VISIONOS",
            clientVersion: "1.02",
            clientIdHeader: "101",
            userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15",
            visitorData: vd,
            extraClientFields: [
                "deviceMake": "Apple",
                "deviceModel": "RealityDevice17,1",
                "osName": "visionOS",
                "osVersion": "26.5.23O471"
            ]
        ) {
            candidates.append(contentsOf: visionStreams)
        }

        // 2. ANDROID_VR client with visitorData (returns direct progressive MP4 + audio/mp4)
        if let vrStreams = await fetchInnerTubeStreams(
            videoId: videoId,
            clientName: "ANDROID_VR",
            clientVersion: "1.65.10",
            clientIdHeader: "28",
            userAgent: "com.google.android.apps.youtube.vr.oculus/1.65.10 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip",
            visitorData: vd,
            extraClientFields: [
                "deviceMake": "Oculus",
                "deviceModel": "Quest 3",
                "androidSdkVersion": 32,
                "osName": "Android",
                "osVersion": "12L"
            ]
        ) {
            candidates.append(contentsOf: vrStreams)
        }

        // 2. IOS client fallback (provides HLS manifest + audio/mp4)
        if candidates.isEmpty,
           let iosStreams = await fetchInnerTubeStreams(
            videoId: videoId,
            clientName: "IOS",
            clientVersion: "20.10.4",
            clientIdHeader: "5",
            userAgent: "com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3 like Mac OS X)",
            visitorData: vd,
            extraClientFields: [
                "deviceMake": "Apple",
                "deviceModel": "iPhone16,2",
                "osName": "iOS",
                "osVersion": "18.3"
            ]
           ) {
            candidates.append(contentsOf: iosStreams)
        }

        // 3. TVHTML5_SIMPLY_EMBEDDED_PLAYER fallback
        if candidates.isEmpty,
           let tvStreams = await fetchInnerTubeStreams(
            videoId: videoId,
            clientName: "TVHTML5_SIMPLY_EMBEDDED_PLAYER",
            clientVersion: "2.0",
            clientIdHeader: "85",
            userAgent: "Mozilla/5.0 (SMART-TV; Linux; Tizen 6.0) AppleWebKit/537.36",
            visitorData: vd,
            extraClientFields: [:]
           ) {
            candidates.append(contentsOf: tvStreams)
        }

        // 4. Piped public API fallbacks (returns direct audio/mp4 streams)
        if candidates.isEmpty {
            let pipedHosts = [
                "https://pipedapi.kavin.rocks",
                "https://pipedapi.adminforge.de",
                "https://api.piped.yt",
                "https://pipedapi.leptons.xyz"
            ]
            for host in pipedHosts {
                if let piped = await fetchPipedStream(host: host, videoId: videoId) {
                    candidates.append(piped)
                    break
                }
            }
        }

        return candidates
    }

    private func fetchInnerTubeStreams(
        videoId: String,
        clientName: String,
        clientVersion: String,
        clientIdHeader: String,
        userAgent: String,
        visitorData: String?,
        extraClientFields: [String: Any]
    ) async -> [ResolvedStream]? {
        var client: [String: Any] = [
            "clientName": clientName,
            "clientVersion": clientVersion,
            "hl": "en",
            "gl": "US"
        ]
        if let visitorData, !visitorData.isEmpty {
            client["visitorData"] = visitorData
        }
        for (k, v) in extraClientFields {
            client[k] = v
        }

        let body: [String: Any] = [
            "context": ["client": client],
            "videoId": videoId,
            "contentCheckOk": true,
            "racyCheckOk": true
        ]

        var request = URLRequest(url: youtubePlayerEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(clientIdHeader, forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(clientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")
        if let visitorData, !visitorData.isEmpty {
            request.setValue(visitorData, forHTTPHeaderField: "X-Goog-Visitor-Id")
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let streamingData = root["streamingData"] as? [String: Any]
        else {
            return nil
        }

        var found: [ResolvedStream] = []

        if let hlsString = streamingData["hlsManifestUrl"] as? String,
           let hlsURL = URL(string: hlsString) {
            found.append(ResolvedStream(url: hlsURL, userAgent: userAgent))
        }

        // Progressive MP4 (e.g. itag 18) plays reliably in iOS AVPlayer without DASH stalling
        let formats = streamingData["formats"] as? [[String: Any]] ?? []
        for fmt in formats {
            if let urlStr = fmt["url"] as? String, let url = URL(string: urlStr) {
                found.append(ResolvedStream(url: url, userAgent: userAgent))
            }
        }

        let adaptive = streamingData["adaptiveFormats"] as? [[String: Any]] ?? []
        let mp4Audio = adaptive
            .filter { ($0["mimeType"] as? String)?.hasPrefix("audio/mp4") == true }
            .sorted { ($0["bitrate"] as? Int ?? 0) > ($1["bitrate"] as? Int ?? 0) }

        for fmt in mp4Audio {
            if let urlStr = fmt["url"] as? String, let url = URL(string: urlStr) {
                found.append(ResolvedStream(url: url, userAgent: userAgent))
            }
        }

        return found.isEmpty ? nil : found
    }

    private func fetchPipedStream(host: String, videoId: String) async -> ResolvedStream? {
        guard let url = URL(string: "\(host)/streams/\(videoId)") else { return nil }
        var request = URLRequest(url: url)
        request.setValue("nikAA/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        if let hlsStr = root["hls"] as? String, let hlsURL = URL(string: hlsStr) {
            return ResolvedStream(url: hlsURL, userAgent: nil)
        }

        let audioStreams = root["audioStreams"] as? [[String: Any]] ?? []
        let m4a = audioStreams
            .filter { ($0["mimeType"] as? String)?.contains("mp4") == true }
            .sorted { ($0["bitrate"] as? Int ?? 0) > ($1["bitrate"] as? Int ?? 0) }

        if let best = m4a.first, let urlStr = best["url"] as? String, let streamURL = URL(string: urlStr) {
            return ResolvedStream(url: streamURL, userAgent: nil)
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
