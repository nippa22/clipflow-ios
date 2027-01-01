import Foundation

struct StreamSummary: Codable {
    let maxResolution: Int?
    let maxResolutionLabel: String?
    let maxFps: Int?
    let maxCodec: String?
    let isHdr: Bool?
    let maxBitrateMbps: Double?

    enum CodingKeys: String, CodingKey {
        case maxResolution = "max_resolution"
        case maxResolutionLabel = "max_resolution_label"
        case maxFps = "max_fps"
        case maxCodec = "max_codec"
        case isHdr = "is_hdr"
        case maxBitrateMbps = "max_bitrate_mbps"
    }
}

struct QualityOption: Codable, Identifiable, Equatable {
    let id: String
    let type: String // "video" or "audio"
    let label: String
    let detail: String
    let badge: String
    let formatId: String?
    let directURL: String?
    let fileExt: String?

    enum CodingKeys: String, CodingKey {
        case id, type, label, detail, badge
        case formatId = "format_id"
        case directURL = "direct_url"
        case fileExt = "file_ext"
    }

    init(
        id: String,
        type: String,
        label: String,
        detail: String,
        badge: String,
        formatId: String? = nil,
        directURL: String? = nil,
        fileExt: String? = nil
    ) {
        self.id = id
        self.type = type
        self.label = label
        self.detail = detail
        self.badge = badge
        self.formatId = formatId
        self.directURL = directURL
        self.fileExt = fileExt
    }
}

struct VideoInfoResponse: Codable {
    let ok: Bool
    let url: String
    let title: String
    let uploader: String
    let platform: String
    let durationString: String?
    let thumbnail: String?
    let watermarkFree: Bool?
    let streamSummary: StreamSummary?
    let options: [QualityOption]

    enum CodingKeys: String, CodingKey {
        case ok, url, title, uploader, platform, thumbnail, options
        case durationString = "duration_string"
        case watermarkFree = "watermark_free"
        case streamSummary = "stream_summary"
    }
}

struct DownloadStartResponse: Codable {
    let ok: Bool
    let jobId: String

    enum CodingKeys: String, CodingKey {
        case ok
        case jobId = "job_id"
    }
}

struct JobProgressResponse: Codable {
    let jobId: String
    let status: String
    let stage: String
    let percent: Double
    let speed: String?
    let eta: String?
    let error: String?
    let downloadUrl: String?
    let filename: String?
    let sizeLabel: String?

    enum CodingKeys: String, CodingKey {
        case status, stage, percent, speed, eta, error, filename
        case jobId = "job_id"
        case downloadUrl = "download_url"
        case sizeLabel = "size_label"
    }
}

struct ApiErrorResponse: Codable {
    let error: String?
}
