import Foundation

/// Standalone on-device extractor for iPhone — works immediately with ZERO PC or Wi-Fi hosting.
final class DirectExtractor {
    enum ExtractError: LocalizedError {
        case invalidURL
        case unsupportedPlatform
        case apiError(String)
        case instagramBlocked

        var errorDescription: String? {
            switch self {
            case .invalidURL:
                return "Please paste a valid http:// or https:// video link."
            case .unsupportedPlatform:
                return "Standalone mode supports TikTok, Instagram Reels, and X/Twitter. (For YouTube 4K, enable Optional PC Server in Settings.)"
            case .apiError(let msg):
                return msg
            case .instagramBlocked:
                return "Instagram restricted anonymous access for this reel. Try another public reel, or turn on Optional PC Server in Settings for cookie-backed Instagram downloads."
            }
        }
    }

    private static let mobileUA =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    static func extract(rawURL: String) async throws -> VideoInfoResponse {
        let cleaned = extractFirstURL(from: rawURL)
        guard let url = URL(string: cleaned),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host?.lowercased() else {
            throw ExtractError.invalidURL
        }

        if host.contains("tiktok") {
            return try await extractTikTok(urlString: cleaned)
        }
        if host.contains("twitter.com") || host.contains("x.com") {
            return try await extractX(urlString: cleaned)
        }
        if host.contains("instagram.com") || host.contains("instagr.am") {
            return try await extractInstagram(urlString: cleaned)
        }
        throw ExtractError.unsupportedPlatform
    }

    private static func extractFirstURL(from input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: #"https?://\S+"#, options: .regularExpression) {
            return String(trimmed[range])
        }
        return trimmed
    }

    // MARK: - TikTok (tikwm.com — verified live, HD no watermark + MP3)
    private struct TikWMResponse: Decodable {
        let code: Int
        let msg: String?
        let data: TikWMData?
    }

    private struct TikWMData: Decodable {
        let id: String?
        let title: String?
        let cover: String?
        let duration: Int?
        let play: String?
        let hdplay: String?
        let size: Int?
        let hd_size: Int?
        let music: String?
        let author: TikWMAuthor?
        let music_info: TikWMMusic?
    }

    private struct TikWMAuthor: Decodable {
        let unique_id: String?
        let nickname: String?
    }

    private struct TikWMMusic: Decodable {
        let title: String?
        let author: String?
    }

    private static func extractTikTok(urlString: String) async throws -> VideoInfoResponse {
        var comps = URLComponents(string: "https://www.tikwm.com/api/")!
        comps.queryItems = [
            URLQueryItem(name: "url", value: urlString),
            URLQueryItem(name: "hd", value: "1")
        ]
        guard let apiURL = comps.url else { throw ExtractError.invalidURL }

        var req = URLRequest(url: apiURL)
        req.timeoutInterval = 25
        req.setValue(mobileUA, forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw ExtractError.apiError("Could not reach TikTok extractor service. Check your internet connection.")
        }

        let decoded = try JSONDecoder().decode(TikWMResponse.self, from: data)
        guard decoded.code == 0, let d = decoded.data else {
            throw ExtractError.apiError(decoded.msg ?? "TikTok video not found or private.")
        }

        var options: [QualityOption] = []
        if let hd = normalizeTikWMURL(d.hdplay), !hd.isEmpty {
            let sz = formatBytes(d.hd_size)
            options.append(
                QualityOption(
                    id: "hd",
                    type: "video",
                    label: "Master HD (No Watermark)",
                    detail: "Original HD MP4" + (sz.isEmpty ? "" : " · \(sz)"),
                    badge: "Zero Drop",
                    directURL: hd,
                    fileExt: "mp4"
                )
            )
        }
        if let sd = normalizeTikWMURL(d.play), !sd.isEmpty {
            let sz = formatBytes(d.size)
            options.append(
                QualityOption(
                    id: "play",
                    type: "video",
                    label: options.isEmpty ? "Best MP4 (No Watermark)" : "Standard MP4 (Fast)",
                    detail: "Clean MP4" + (sz.isEmpty ? "" : " · \(sz)"),
                    badge: "No WM",
                    directURL: sd,
                    fileExt: "mp4"
                )
            )
        }
        if let music = normalizeTikWMURL(d.music), !music.isEmpty {
            let track = d.music_info?.title ?? "Original Sound"
            options.append(
                QualityOption(
                    id: "mp3",
                    type: "audio",
                    label: "MP3 Audio",
                    detail: track,
                    badge: "Audio",
                    directURL: music,
                    fileExt: "mp3"
                )
            )
        }

        guard !options.isEmpty else {
            throw ExtractError.apiError("No downloadable video found for this TikTok link.")
        }

        let author = d.author?.unique_id.map { "@\($0)" } ?? d.author?.nickname ?? "TikTok"
        let title = (d.title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "TikTok Video"
        let durStr = d.duration.map { formatDuration($0) }

        return VideoInfoResponse(
            ok: true,
            url: urlString,
            title: title,
            uploader: author,
            platform: "TikTok",
            durationString: durStr,
            thumbnail: normalizeTikWMURL(d.cover),
            watermarkFree: true,
            streamSummary: StreamSummary(
                maxResolution: d.hdplay != nil ? 1080 : 720,
                maxResolutionLabel: d.hdplay != nil ? "HD" : "MP4",
                maxFps: 60,
                maxCodec: "MP4",
                isHdr: false,
                maxBitrateMbps: nil
            ),
            options: options
        )
    }

    private static func normalizeTikWMURL(_ raw: String?) -> String? {
        guard let raw = raw, !raw.isEmpty else { return nil }
        if raw.hasPrefix("http") { return raw }
        if raw.hasPrefix("/") { return "https://www.tikwm.com\(raw)" }
        return raw
    }

    // MARK: - X / Twitter (api.fxtwitter.com — verified live JSON)
    private struct FxResponse: Decodable {
        let code: Int?
        let tweet: FxTweet?
    }

    private struct FxTweet: Decodable {
        let text: String?
        let author: FxAuthor?
        let media: FxMedia?
    }

    private struct FxAuthor: Decodable {
        let name: String?
        let screen_name: String?
    }

    private struct FxMedia: Decodable {
        let videos: [FxVideo]?
    }

    private struct FxVideo: Decodable {
        let url: String?
        let thumbnail_url: String?
        let width: Int?
        let height: Int?
        let duration: Double?
        let variants: [FxVariant]?
    }

    private struct FxVariant: Decodable {
        let url: String?
        let content_type: String?
        let bitrate: Int?
    }

    private static func extractX(urlString: String) async throws -> VideoInfoResponse {
        guard let idRange = urlString.range(of: #"/status/(\d+)"#, options: .regularExpression) else {
            throw ExtractError.apiError("Please paste a valid X/Twitter post link containing /status/.")
        }
        let statusId = urlString[idRange].replacingOccurrences(of: "/status/", with: "")
        guard let apiURL = URL(string: "https://api.fxtwitter.com/status/\(statusId)") else {
            throw ExtractError.invalidURL
        }

        var req = URLRequest(url: apiURL)
        req.timeoutInterval = 20
        req.setValue("ClipFlow/2.0", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw ExtractError.apiError("Could not load this X post.")
        }

        let decoded = try JSONDecoder().decode(FxResponse.self, from: data)
        guard let tweet = decoded.tweet, let vid = tweet.media?.videos?.first else {
            throw ExtractError.apiError("No video found in this X/Twitter post.")
        }

        let mp4Variants = (vid.variants ?? [])
            .filter { ($0.content_type ?? "").contains("mp4") && ($0.url?.hasPrefix("http") == true) }
            .sorted { ($0.bitrate ?? 0) > ($1.bitrate ?? 0) }

        var options: [QualityOption] = []
        if !mp4Variants.isEmpty {
            for (idx, v) in mp4Variants.prefix(4).enumerated() {
                let kbps = (v.bitrate ?? 0) / 1000
                let label = idx == 0 ? "Best Original MP4" : "MP4 Quality \(idx + 1)"
                options.append(
                    QualityOption(
                        id: "x_\(idx)",
                        type: "video",
                        label: label,
                        detail: kbps > 0 ? String(format: "%.1f Mbps · Direct Stream", Double(kbps) / 1000.0) : "Direct MP4",
                        badge: idx == 0 ? "Zero Drop" : "MP4",
                        directURL: v.url,
                        fileExt: "mp4"
                    )
                )
            }
        } else if let direct = vid.url {
            options.append(
                QualityOption(
                    id: "x_best",
                    type: "video",
                    label: "Best Original MP4",
                    detail: "Direct MP4 Stream",
                    badge: "Zero Drop",
                    directURL: direct,
                    fileExt: "mp4"
                )
            )
        }

        let maxDim = max(vid.width ?? 0, vid.height ?? 0)
        let resLabel = maxDim >= 2160 ? "4K" : (maxDim >= 1440 ? "2K" : (maxDim >= 1080 ? "1080p" : (maxDim > 0 ? "HD" : "MP4")))

        return VideoInfoResponse(
            ok: true,
            url: urlString,
            title: tweet.text?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120).description ?? "X Video",
            uploader: tweet.author?.screen_name.map { "@\($0)" } ?? "X",
            platform: "X",
            durationString: vid.duration.map { formatDuration(Int($0)) },
            thumbnail: vid.thumbnail_url,
            watermarkFree: true,
            streamSummary: StreamSummary(
                maxResolution: min(vid.width ?? 1080, vid.height ?? 1080),
                maxResolutionLabel: resLabel,
                maxFps: nil,
                maxCodec: "H.264",
                isHdr: false,
                maxBitrateMbps: nil
            ),
            options: options
        )
    }

    // MARK: - Instagram Reels / Posts (direct embed & public meta extraction)
    private static func extractInstagram(urlString: String) async throws -> VideoInfoResponse {
        guard let code = extractIGShortcode(from: urlString) else {
            throw ExtractError.apiError("Please paste a valid Instagram Reel or Post link.")
        }

        let candidates = [
            "https://www.instagram.com/reel/\(code)/embed/captioned/",
            "https://www.instagram.com/p/\(code)/embed/captioned/",
            "https://www.instagram.com/reel/\(code)/"
        ]

        var foundVideo: String?
        var foundThumb: String?
        var foundTitle: String?

        for candidate in candidates {
            guard let u = URL(string: candidate) else { continue }
            var req = URLRequest(url: u)
            req.timeoutInterval = 15
            req.setValue(mobileUA, forHTTPHeaderField: "User-Agent")
            req.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
            req.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")

            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let html = String(data: data, encoding: .utf8) else {
                continue
            }

            if foundVideo == nil {
                foundVideo = firstRegexMatch(in: html, pattern: #""video_url"\s*:\s*"([^"]+)""#)
                    ?? firstRegexMatch(in: html, pattern: #"<meta\s+property="og:video(?::secure_url)?"\s+content="([^"]+)""#)
                    ?? firstRegexMatch(in: html, pattern: #"\\"video_url\\"\s*:\s*\\"([^\\]+)\\""#)
            }
            if foundThumb == nil {
                foundThumb = firstRegexMatch(in: html, pattern: #""display_url"\s*:\s*"([^"]+)""#)
                    ?? firstRegexMatch(in: html, pattern: #"<meta\s+property="og:image"\s+content="([^"]+)""#)
            }
            if foundTitle == nil {
                foundTitle = firstRegexMatch(in: html, pattern: #"<meta\s+property="og:title"\s+content="([^"]+)""#)
            }

            if foundVideo != nil { break }
        }

        guard let rawVideo = foundVideo,
              let videoURL = unescapeWebURL(rawVideo),
              videoURL.hasPrefix("http") else {
            throw ExtractError.instagramBlocked
        }

        let thumbURL = foundThumb.flatMap { unescapeWebURL($0) }
        let title = (foundTitle.map { decodeHTMLEntities($0) })?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Instagram Reel"

        return VideoInfoResponse(
            ok: true,
            url: urlString,
            title: title.isEmpty ? "Instagram Reel" : title,
            uploader: "Instagram",
            platform: "Instagram",
            durationString: nil,
            thumbnail: thumbURL,
            watermarkFree: true,
            streamSummary: StreamSummary(
                maxResolution: 1080,
                maxResolutionLabel: "HD",
                maxFps: 60,
                maxCodec: "MP4",
                isHdr: false,
                maxBitrateMbps: nil
            ),
            options: [
                QualityOption(
                    id: "ig_best",
                    type: "video",
                    label: "Best Original Reel (MP4)",
                    detail: "Direct CDN stream · Zero re-encode",
                    badge: "Zero Drop",
                    directURL: videoURL,
                    fileExt: "mp4"
                )
            ]
        )
    }

    private static func extractIGShortcode(from url: String) -> String? {
        let pattern = #"instagram\.com/(?:reel|reels|p|tv)/([A-Za-z0-9_-]+)"#
        return firstRegexMatch(in: url, pattern: pattern)
    }

    private static func firstRegexMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges >= 2 else { return nil }
        return ns.substring(with: match.range(at: 1))
    }

    private static func unescapeWebURL(_ raw: String) -> String? {
        var s = raw
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "\\u0026", with: "&")
            .replacingOccurrences(of: "\\u0025", with: "%")
            .replacingOccurrences(of: "\\u003d", with: "=")
            .replacingOccurrences(of: "&amp;", with: "&")
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }

    private static func decodeHTMLEntities(_ raw: String) -> String {
        raw.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#x27;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }

    private static func formatBytes(_ bytes: Int?) -> String {
        guard let bytes = bytes, bytes > 0 else { return "" }
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1.0 { return String(format: "%.1f MB", mb) }
        return String(format: "%.0f KB", Double(bytes) / 1024.0)
    }

    private static func formatDuration(_ sec: Int) -> String {
        guard sec > 0 else { return "" }
        return String(format: "%d:%02d", sec / 60, sec % 60)
    }
}
