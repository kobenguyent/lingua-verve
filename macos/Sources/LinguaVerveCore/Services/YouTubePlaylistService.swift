import Foundation

/// A single episode inside a YouTube playlist (e.g. Lesson 1 of Learn German A1).
public struct YouTubePlaylistEpisode: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let videoId: String
    public let index: Int
    public let title: String
    public let durationLabel: String

    public var id: String { videoId }

    public var thumbnailURL: URL? {
        guard LearningResourceURLValidator.isValidYouTubeVideoID(videoId) else { return nil }
        return URL(string: "https://i.ytimg.com/vi/\(videoId)/mqdefault.jpg")
    }

    public init(videoId: String, index: Int, title: String, durationLabel: String = "") {
        self.videoId = videoId
        self.index = index
        self.title = title
        self.durationLabel = durationLabel
    }
}

/// Fetches and caches full ordered episode lists for public YouTube playlists without any API key.
/// Parses YouTube's embedded `ytInitialData` (`lockupViewModel` & `playlistVideoRenderer`) with
/// automatic fallback to YouTube's official Atom RSS feed (`/feeds/videos.xml?playlist_id=...`).
public actor YouTubePlaylistService {
    public static let shared = YouTubePlaylistService()

    private var memoryCache: [String: [YouTubePlaylistEpisode]] = [:]
    private let cacheDirectory: URL

    public init(cacheDirectory: URL? = nil) {
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.cacheDirectory = base
                .appendingPathComponent("LinguaVerve", isDirectory: true)
                .appendingPathComponent("youtube-playlists", isDirectory: true)
        }
    }

    public func fetchEpisodes(for playlistId: String, forceRefresh: Bool = false) async -> [YouTubePlaylistEpisode] {
        guard LearningResourceURLValidator.isValidYouTubePlaylistID(playlistId) else { return [] }

        if !forceRefresh {
            if let cached = memoryCache[playlistId], !cached.isEmpty {
                return cached
            }
            if let diskCached = loadFromDisk(playlistId: playlistId), !diskCached.isEmpty {
                memoryCache[playlistId] = diskCached
                return diskCached
            }
        }

        var episodes = await fetchFromPlaylistPage(playlistId: playlistId)
        if episodes.isEmpty {
            episodes = await fetchFromAtomRSS(playlistId: playlistId)
        }

        if !episodes.isEmpty {
            memoryCache[playlistId] = episodes
            saveToDisk(episodes, playlistId: playlistId)
        }
        return episodes
    }

    // MARK: - Primary Parser: YouTube Playlist HTML (`ytInitialData`)

    private func fetchFromPlaylistPage(playlistId: String) async -> [YouTubePlaylistEpisode] {
        guard let url = URL(string: "https://www.youtube.com/playlist?list=\(playlistId)") else { return [] }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
            forHTTPHeaderField: "User-Agent"
        )
        req.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let html = String(data: data, encoding: .utf8) else {
                return []
            }
            return Self.parseEpisodesFromPlaylistHTML(html)
        } catch {
            return []
        }
    }

    public static func parseEpisodesFromPlaylistHTML(_ html: String) -> [YouTubePlaylistEpisode] {
        guard let jsonString = extractInitialDataJSON(from: html),
              let jsonData = jsonString.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: jsonData) else {
            return []
        }

        var results: [YouTubePlaylistEpisode] = []
        var seen: Set<String> = []

        func walk(_ node: Any) {
            if let dict = node as? [String: Any] {
                if let lv = dict["lockupViewModel"] as? [String: Any],
                   let vid = lv["contentId"] as? String,
                   LearningResourceURLValidator.isValidYouTubeVideoID(vid),
                   !seen.contains(vid) {
                    let title = ((lv["metadata"] as? [String: Any])?["lockupMetadataViewModel"] as? [String: Any])
                        .flatMap { $0["title"] as? [String: Any] }
                        .flatMap { $0["content"] as? String } ?? ""

                    var duration = ""
                    if let thumb = (lv["contentImage"] as? [String: Any])?["thumbnailViewModel"] as? [String: Any],
                       let overlays = thumb["overlays"] as? [[String: Any]] {
                        for ov in overlays {
                            if let bottom = ov["thumbnailBottomOverlayViewModel"] as? [String: Any],
                               let badges = bottom["badges"] as? [[String: Any]] {
                                for badge in badges {
                                    if let text = (badge["thumbnailBadgeViewModel"] as? [String: Any])?["text"] as? String,
                                       text.contains(":") {
                                        duration = text
                                    }
                                }
                            }
                        }
                    }

                    let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleanTitle.isEmpty {
                        seen.insert(vid)
                        results.append(YouTubePlaylistEpisode(
                            videoId: vid,
                            index: results.count + 1,
                            title: cleanTitle,
                            durationLabel: duration
                        ))
                    }
                } else if let r = dict["playlistVideoRenderer"] as? [String: Any],
                          let vid = r["videoId"] as? String,
                          LearningResourceURLValidator.isValidYouTubeVideoID(vid),
                          !seen.contains(vid) {
                    let runs = (r["title"] as? [String: Any])?["runs"] as? [[String: Any]] ?? []
                    let title = runs.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
                    let duration = (r["lengthText"] as? [String: Any])?["simpleText"] as? String ?? ""
                    if !title.isEmpty {
                        seen.insert(vid)
                        results.append(YouTubePlaylistEpisode(
                            videoId: vid,
                            index: results.count + 1,
                            title: title,
                            durationLabel: duration
                        ))
                    }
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

    private static func extractInitialDataJSON(from html: String) -> String? {
        let markers = ["var ytInitialData = ", "window[\"ytInitialData\"] = "]
        for marker in markers {
            guard let startRange = html.range(of: marker) else { continue }
            let afterMarker = html[startRange.upperBound...]
            guard let endRange = afterMarker.range(of: ";</script>") else { continue }
            return String(afterMarker[..<endRange.lowerBound])
        }
        return nil
    }

    // MARK: - Fallback Parser: Official YouTube Atom RSS Feed

    private func fetchFromAtomRSS(playlistId: String) async -> [YouTubePlaylistEpisode] {
        guard let url = URL(string: "https://www.youtube.com/feeds/videos.xml?playlist_id=\(playlistId)") else { return [] }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let xml = String(data: data, encoding: .utf8) else {
                return []
            }
            return Self.parseEpisodesFromAtomXML(xml)
        } catch {
            return []
        }
    }

    public static func parseEpisodesFromAtomXML(_ xml: String) -> [YouTubePlaylistEpisode] {
        let pattern = #"<entry>.*?<yt:videoId>([A-Za-z0-9_-]{11})</yt:videoId>.*?<title>(.*?)</title>.*?</entry>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else {
            return []
        }
        let ns = xml as NSString
        let matches = regex.matches(in: xml, range: NSRange(location: 0, length: ns.length))
        var results: [YouTubePlaylistEpisode] = []
        var seen: Set<String> = []
        for match in matches {
            let vid = ns.substring(with: match.range(at: 1))
            guard !seen.contains(vid) else { continue }
            seen.insert(vid)
            let rawTitle = ns.substring(with: match.range(at: 2))
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            results.append(YouTubePlaylistEpisode(videoId: vid, index: results.count + 1, title: rawTitle))
        }
        return results
    }

    // MARK: - Disk Cache (24h TTL)

    private struct DiskPayload: Codable {
        let cachedAt: Date
        let episodes: [YouTubePlaylistEpisode]
    }

    private func cacheFileURL(for playlistId: String) -> URL {
        cacheDirectory.appendingPathComponent("\(playlistId).json", isDirectory: false)
    }

    private func loadFromDisk(playlistId: String) -> [YouTubePlaylistEpisode]? {
        let url = cacheFileURL(for: playlistId)
        guard let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(DiskPayload.self, from: data) else {
            return nil
        }
        guard Date().timeIntervalSince(payload.cachedAt) < 86_400 else { return nil }
        return payload.episodes
    }

    private func saveToDisk(_ episodes: [YouTubePlaylistEpisode], playlistId: String) {
        let fm = FileManager.default
        try? fm.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        let payload = DiskPayload(cachedAt: Date(), episodes: episodes)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: cacheFileURL(for: playlistId), options: .atomic)
        }
    }
}
