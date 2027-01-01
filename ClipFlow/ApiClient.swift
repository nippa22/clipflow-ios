import Foundation

final class ApiClient {
    enum ClientError: LocalizedError {
        case badServerURL
        case serverMessage(String)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .badServerURL:
                return "Invalid ClipFlow server URL. Use e.g. http://192.168.1.8:8765"
            case .serverMessage(let msg):
                return msg
            case .invalidResponse:
                return "Unexpected response from ClipFlow PC server."
            }
        }
    }

    static func normalizedBase(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    static func fetchInfo(serverBase: String, videoURL: String) async throws -> VideoInfoResponse {
        guard let url = URL(string: "\(normalizedBase(serverBase))/api/info") else {
            throw ClientError.badServerURL
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["url": videoURL])

        let (data, response) = try await URLSession.shared.data(for: req)
        try validate(data: data, response: response)
        return try JSONDecoder().decode(VideoInfoResponse.self, from: data)
    }

    static func startDownload(
        serverBase: String,
        video: VideoInfoResponse,
        option: QualityOption,
        container: String
    ) async throws -> String {
        guard let url = URL(string: "\(normalizedBase(serverBase))/api/download") else {
            throw ClientError.badServerURL
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var payload: [String: Any] = [
            "url": video.url,
            "mode": option.id,
            "container": container,
            "quality_label": option.label,
            "title": video.title,
            "uploader": video.uploader,
            "platform": video.platform,
            "thumbnail": video.thumbnail ?? ""
        ]
        if let fid = option.formatId {
            payload["format_id"] = fid
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: req)
        try validate(data: data, response: response)
        return try JSONDecoder().decode(DownloadStartResponse.self, from: data).jobId
    }

    static func pollProgress(serverBase: String, jobId: String) async throws -> JobProgressResponse {
        guard let url = URL(string: "\(normalizedBase(serverBase))/api/progress/\(jobId)") else {
            throw ClientError.badServerURL
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        try validate(data: data, response: response)
        return try JSONDecoder().decode(JobProgressResponse.self, from: data)
    }

    static func downloadFile(serverBase: String, relativeDownloadURL: String, filename: String) async throws -> URL {
        guard let url = URL(string: "\(normalizedBase(serverBase))\(relativeDownloadURL)") else {
            throw ClientError.badServerURL
        }
        let (tempURL, response) = try await URLSession.shared.download(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw ClientError.invalidResponse
        }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dest = docs.appendingPathComponent(filename)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tempURL, to: dest)
        return dest
    }

    private static func validate(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw ClientError.invalidResponse
        }
        if !(200...299).contains(http.statusCode) {
            if let apiErr = try? JSONDecoder().decode(ApiErrorResponse.self, from: data),
               let msg = apiErr.error, !msg.isEmpty {
                throw ClientError.serverMessage(msg)
            }
            throw ClientError.serverMessage("Server returned HTTP \(http.statusCode)")
        }
    }
}
