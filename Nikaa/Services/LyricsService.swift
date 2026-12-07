import Foundation

actor LyricsService {
    static let shared = LyricsService()

    private struct LRCLibResponse: Decodable {
        let syncedLyrics: String?
        let plainLyrics: String?
    }

    func fetchLyrics(title: String, artist: String, duration: TimeInterval) async -> [LyricLine] {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "duration", value: String(Int(duration)))
        ]

        guard let url = components.url else { return [] }
        var request = URLRequest(url: url)
        request.setValue("nikAA/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return []
            }
            let decoded = try JSONDecoder().decode(LRCLibResponse.self, from: data)
            if let synced = decoded.syncedLyrics, !synced.isEmpty {
                return parseLRC(synced)
            }
            if let plain = decoded.plainLyrics, !plain.isEmpty {
                return plain
                    .components(separatedBy: .newlines)
                    .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                    .enumerated()
                    .map { index, line in
                        LyricLine(timestamp: Double(index) * 4.0, text: line)
                    }
            }
        } catch {
            return []
        }

        return []
    }

    private func parseLRC(_ lrc: String) -> [LyricLine] {
        let pattern = #"\[(\d{2}):(\d{2})\.(\d{2,3})\](.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        var lines: [LyricLine] = []
        for rawLine in lrc.components(separatedBy: .newlines) {
            let nsRange = NSRange(rawLine.startIndex..<rawLine.endIndex, in: rawLine)
            guard let match = regex.firstMatch(in: rawLine, range: nsRange),
                  let minRange = Range(match.range(at: 1), in: rawLine),
                  let secRange = Range(match.range(at: 2), in: rawLine),
                  let msRange = Range(match.range(at: 3), in: rawLine),
                  let textRange = Range(match.range(at: 4), in: rawLine)
            else { continue }

            let minutes = Double(rawLine[minRange]) ?? 0
            let seconds = Double(rawLine[secRange]) ?? 0
            let msStr = String(rawLine[msRange])
            let ms = (Double(msStr) ?? 0) / (msStr.count == 3 ? 1000.0 : 100.0)
            let text = String(rawLine[textRange]).trimmingCharacters(in: .whitespaces)
            if !text.isEmpty {
                lines.append(LyricLine(timestamp: minutes * 60 + seconds + ms, text: text))
            }
        }
        return lines.sorted { $0.timestamp < $1.timestamp }
    }
}
