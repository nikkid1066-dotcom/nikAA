import CommonCrypto
import Foundation

actor JioSaavnService {
    static let shared = JioSaavnService()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        return URLSession(configuration: config)
    }()

    func searchSongs(query: String, limit: Int = 15) async -> [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var components = URLComponents(string: "https://www.jiosaavn.com/api.php")!
        components.queryItems = [
            URLQueryItem(name: "__call", value: "search.getResults"),
            URLQueryItem(name: "_format", value: "json"),
            URLQueryItem(name: "_marker", value: "0"),
            URLQueryItem(name: "cc", value: "in"),
            URLQueryItem(name: "includeMetaTags", value: "1"),
            URLQueryItem(name: "n", value: String(limit)),
            URLQueryItem(name: "q", value: trimmed)
        ]

        guard let url = components.url else { return [] }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let results = root["results"] as? [[String: Any]]
        else {
            return []
        }

        return results.compactMap { item in
            guard let id = item["id"] as? String, !id.isEmpty else { return nil }
            let rawTitle = (item["song"] as? String) ?? (item["title"] as? String) ?? "Unknown"
            let rawArtist = (item["primary_artists"] as? String)
                ?? (item["singers"] as? String)
                ?? "JioSaavn Artist"
            let rawAlbum = item["album"] as? String
            let durationVal = Double((item["duration"] as? String) ?? "") ?? (item["duration"] as? Double) ?? 210
            let imageStr = (item["image"] as? String)?.replacingOccurrences(of: "150x150", with: "500x500")

            return Track(
                id: "js:\(id)",
                title: unescapeHTML(rawTitle),
                artist: unescapeHTML(rawArtist),
                album: rawAlbum.map { unescapeHTML($0) },
                durationSeconds: durationVal,
                artworkURL: imageStr.flatMap { URL(string: $0) },
                streamURL: nil
            )
        }
    }

    func resolveStreamURL(songId: String, quality: AudioQualityTier = .max) async -> URL? {
        let cleanId = songId.hasPrefix("js:") ? String(songId.dropFirst(3)) : songId
        var components = URLComponents(string: "https://www.jiosaavn.com/api.php")!
        components.queryItems = [
            URLQueryItem(name: "__call", value: "song.getDetails"),
            URLQueryItem(name: "_format", value: "json"),
            URLQueryItem(name: "_marker", value: "0"),
            URLQueryItem(name: "cc", value: "in"),
            URLQueryItem(name: "pids", value: cleanId)
        ]

        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        var songDict: [String: Any]?
        if let songs = root["songs"] as? [[String: Any]], let first = songs.first {
            songDict = first
        } else if let byId = root[cleanId] as? [String: Any] {
            songDict = byId
        }

        guard let songDict else { return nil }

        if let encrypted = songDict["encrypted_media_url"] as? String,
           let decrypted = decryptMediaURL(encrypted) {
            let is320 = (songDict["320kbps"] as? String) == "true" || (songDict["320kbps"] as? Bool) == true
            let suffix = quality == .saver ? "_96.mp4" : (is320 ? "_320.mp4" : "_160.mp4")
            let upgraded = decrypted.replacingOccurrences(of: "_96.mp4", with: suffix)
            return URL(string: upgraded)
        }

        if let preview = songDict["media_preview_url"] as? String {
            return URL(string: preview)
        }

        return nil
    }

    func findBestMatchStream(title: String, artist: String, quality: AudioQualityTier = .max) async -> URL? {
        let query = "\(title) \(artist)".trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = await searchSongs(query: query, limit: 3)
        for match in matches {
            if let url = await resolveStreamURL(songId: match.id, quality: quality) {
                return url
            }
        }
        return nil
    }

    private func decryptMediaURL(_ encryptedBase64: String) -> String? {
        guard let cipherData = Data(base64Encoded: encryptedBase64) else { return nil }
        let keyBytes = Array("38346591".utf8)
        let outLength = cipherData.count + kCCBlockSizeDES
        var outData = Data(count: outLength)
        var numBytesDecrypted: size_t = 0

        let status = outData.withUnsafeMutableBytes { outPtr in
            cipherData.withUnsafeBytes { inPtr in
                CCCrypt(
                    CCOperation(kCCDecrypt),
                    CCAlgorithm(kCCAlgorithmDES),
                    CCOptions(kCCOptionPKCS7Padding | kCCOptionECBMode),
                    keyBytes,
                    kCCKeySizeDES,
                    nil,
                    inPtr.baseAddress,
                    cipherData.count,
                    outPtr.baseAddress,
                    outLength,
                    &numBytesDecrypted
                )
            }
        }

        guard status == kCCSuccess else { return nil }
        outData.removeSubrange(numBytesDecrypted..<outData.count)
        return String(data: outData, encoding: .utf8)
    }

    private func unescapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&#039;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }
}
