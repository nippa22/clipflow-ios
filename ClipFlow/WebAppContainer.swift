import Foundation
import Photos
import SwiftUI
import UIKit
import WebKit

/// Custom URL scheme handler that serves the bundled ClipFlow web UI (`clipflow://app/...`)
/// and bridges `/api/*` calls directly to on-device iOS extraction & downloading.
final class ClipFlowSchemeHandler: NSObject, WKURLSchemeHandler {
    private let queue = DispatchQueue(label: "com.clipflow.scheme", qos: .userInitiated)
    private var activeTasks: [ObjectIdentifier: Task<Void, Never>] = [:]
    private let lock = NSLock()

    // In-memory job tracking for /api/download + /api/progress/<id>
    private struct JobState {
        var status: String // queued, downloading, completed, error
        var percent: Double
        var speed: String
        var eta: String
        var filename: String?
        var error: String?
    }
    private var jobs: [String: JobState] = [:]
    private var lastExtracted: [String: VideoInfoResponse] = [:]

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        let taskId = ObjectIdentifier(urlSchemeTask)
        let request = urlSchemeTask.request
        guard let url = request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }

        let path = url.path.isEmpty ? "/" : url.path

        if path.hasPrefix("/api/") {
            let t = Task {
                await handleAPI(path: path, request: request, task: urlSchemeTask)
                self.removeTask(taskId)
            }
            lock.lock()
            activeTasks[taskId] = t
            lock.unlock()
            return
        }

        queue.async {
            self.serveStatic(path: path, url: url, task: urlSchemeTask)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        let taskId = ObjectIdentifier(urlSchemeTask)
        lock.lock()
        let t = activeTasks.removeValue(forKey: taskId)
        lock.unlock()
        t?.cancel()
    }

    private func removeTask(_ id: ObjectIdentifier) {
        lock.lock()
        activeTasks.removeValue(forKey: id)
        lock.unlock()
    }

    // MARK: - Static Bundle Serving
    private func serveStatic(path: String, url: URL, task: WKURLSchemeTask) {
        let cleanPath = path == "/" ? "index.html" : String(path.dropFirst())
        let safeRel = cleanPath.replacingOccurrences(of: "..", with: "")

        guard let webRoot = Bundle.main.url(forResource: "WebApp", withExtension: nil) else {
            sendResponse(task: task, url: url, status: 404, mime: "text/plain", data: Data("WebApp missing".utf8))
            return
        }

        let fileURL = webRoot.appendingPathComponent(safeRel)
        guard let data = try? Data(contentsOf: fileURL) else {
            sendResponse(task: task, url: url, status: 404, mime: "text/plain", data: Data("Not found".utf8))
            return
        }

        let mime = mimeType(for: fileURL.pathExtension.lowercased())
        sendResponse(task: task, url: url, status: 200, mime: mime, data: data)
    }

    private func mimeType(for ext: String) -> String {
        switch ext {
        case "html": return "text/html; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "js": return "application/javascript; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "svg": return "image/svg+xml"
        case "mp4": return "video/mp4"
        case "m4a": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        default: return "application/octet-stream"
        }
    }

    // MARK: - On-Device API Bridge
    private func handleAPI(path: String, request: URLRequest, task: WKURLSchemeTask) async {
        guard let url = request.url else { return }
        let method = (request.httpMethod ?? "GET").uppercased()
        let bodyData = request.httpBody ?? Data()
        let bodyJSON = (try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any]) ?? [:]

        // 1. Status & Settings
        if path == "/api/status" {
            let history = loadHistory()
            sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "history_count": history.count])
            return
        }

        if path == "/api/settings" {
            sendJSON(task: task, url: url, status: 200, obj: [
                "ok": true,
                "ytdlp_version": "iOS On-Device",
                "ffmpeg_ready": true
            ])
            return
        }

        // 2. Auth (Local on-device accounts stored in UserDefaults)
        if path == "/api/auth/me" {
            let user = UserDefaults.standard.string(forKey: "cf_current_user")
            if let user = user, !user.isEmpty {
                sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "authenticated": true, "username": user])
            } else {
                sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "authenticated": false, "username": NSNull()])
            }
            return
        }

        if path == "/api/auth/register" && method == "POST" {
            let rawUser = (bodyJSON["username"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let pw = bodyJSON["password"] as? String ?? ""
            guard rawUser.count >= 3, pw.count >= 4 else {
                sendJSON(task: task, url: url, status: 400, obj: ["ok": false, "error": "Username (3+) and password (4+) required."])
                return
            }
            var users = UserDefaults.standard.dictionary(forKey: "cf_users") as? [String: String] ?? [:]
            if users[rawUser] != nil {
                sendJSON(task: task, url: url, status: 409, obj: ["ok": false, "error": "Account already exists."])
                return
            }
            users[rawUser] = pw
            UserDefaults.standard.set(users, forKey: "cf_users")
            UserDefaults.standard.set(rawUser, forKey: "cf_current_user")
            sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "username": rawUser])
            return
        }

        if path == "/api/auth/login" && method == "POST" {
            let rawUser = (bodyJSON["username"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let pw = bodyJSON["password"] as? String ?? ""
            let users = UserDefaults.standard.dictionary(forKey: "cf_users") as? [String: String] ?? [:]
            guard let stored = users[rawUser], stored == pw else {
                sendJSON(task: task, url: url, status: 401, obj: ["ok": false, "error": "Invalid username or password."])
                return
            }
            UserDefaults.standard.set(rawUser, forKey: "cf_current_user")
            sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "username": rawUser])
            return
        }

        if path == "/api/auth/logout" && method == "POST" {
            UserDefaults.standard.removeObject(forKey: "cf_current_user")
            sendJSON(task: task, url: url, status: 200, obj: ["ok": true])
            return
        }

        // 3. History
        if path == "/api/history" {
            if method == "DELETE" {
                saveHistory([])
                sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "history": []])
                return
            }
            sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "history": loadHistory()])
            return
        }

        // 4. Video Info Extraction
        if path == "/api/info" && method == "POST" {
            let rawURL = bodyJSON["url"] as? String ?? ""
            do {
                let info = try await DirectExtractor.extract(rawURL: rawURL)
                lock.lock()
                lastExtracted[rawURL] = info
                lock.unlock()
                let encoded = try JSONEncoder().encode(info)
                sendResponse(task: task, url: url, status: 200, mime: "application/json; charset=utf-8", data: encoded)
            } catch {
                sendJSON(task: task, url: url, status: 400, obj: ["ok": false, "error": error.localizedDescription])
            }
            return
        }

        // 5. Video Download
        if path == "/api/download" && method == "POST" {
            let rawURL = bodyJSON["url"] as? String ?? ""
            let optionId = bodyJSON["option_id"] as? String ?? ""
            let jobId = UUID().uuidString

            lock.lock()
            let cached = lastExtracted[rawURL]
            jobs[jobId] = JobState(status: "queued", percent: 0, speed: "Starting...", eta: "--", filename: nil, error: nil)
            lock.unlock()

            Task {
                do {
                    let info: VideoInfoResponse
                    if let c = cached {
                        info = c
                    } else {
                        info = try await DirectExtractor.extract(rawURL: rawURL)
                    }
                    let chosen = info.options.first(where: { $0.id == optionId }) ?? info.options.first
                    guard let directStr = chosen?.directURL, let remoteURL = URL(string: directStr) else {
                        throw DirectExtractor.ExtractError.apiError("No direct stream URL found.")
                    }

                    let ext = chosen?.fileExt ?? (chosen?.type == "audio" ? "m4a" : "mp4")
                    let rawTitle = info.title.isEmpty ? "ClipFlow_Video" : info.title
                    let safeTitle = rawTitle
                        .replacingOccurrences(of: "[^a-zA-Z0-9._-]+", with: "_", options: .regularExpression)
                        .prefix(48)
                    let filename = "\(safeTitle)_\(Int(Date().timeIntervalSince1970)).\(ext)"

                    let downloader = StreamDownloader()
                    let localURL = try await downloader.download(from: remoteURL, saveAs: filename) { pct, speed, eta in
                        self.lock.lock()
                        self.jobs[jobId] = JobState(status: "downloading", percent: pct, speed: speed, eta: eta, filename: filename, error: nil)
                        self.lock.unlock()
                    }

                    if ext == "mp4" || ext == "mov" {
                        try? await PhotosSaver.saveVideoToPhotos(fileURL: localURL)
                    }

                    var hist = self.loadHistory()
                    let entry: [String: Any] = [
                        "id": jobId,
                        "title": info.title.isEmpty ? filename : info.title,
                        "filename": filename,
                        "platform": info.platform,
                        "quality": chosen?.label ?? "HD",
                        "timestamp": Int(Date().timeIntervalSince1970)
                    ]
                    hist.insert(entry, at: 0)
                    if hist.count > 30 { hist = Array(hist.prefix(30)) }
                    self.saveHistory(hist)

                    self.lock.lock()
                    self.jobs[jobId] = JobState(status: "completed", percent: 100, speed: "Saved", eta: "0s", filename: filename, error: nil)
                    self.lock.unlock()
                } catch {
                    self.lock.lock()
                    self.jobs[jobId] = JobState(status: "error", percent: 0, speed: "", eta: "", filename: nil, error: error.localizedDescription)
                    self.lock.unlock()
                }
            }

            sendJSON(task: task, url: url, status: 200, obj: ["ok": true, "job_id": jobId])
            return
        }

        // 6. Job Progress
        if path.hasPrefix("/api/progress/") {
            let jobId = String(path.dropFirst("/api/progress/".count))
            lock.lock()
            let job = jobs[jobId]
            lock.unlock()
            if let job = job {
                var payload: [String: Any] = [
                    "ok": true,
                    "status": job.status,
                    "percent": job.percent,
                    "speed": job.speed,
                    "eta": job.eta
                ]
                if let fn = job.filename { payload["filename"] = fn }
                if let err = job.error { payload["error"] = err }
                sendJSON(task: task, url: url, status: 200, obj: payload)
            } else {
                sendJSON(task: task, url: url, status: 404, obj: ["ok": false, "error": "Job not found"])
            }
            return
        }

        // 7. Serve Saved File from Documents
        if path.hasPrefix("/api/file/") {
            let rawName = String(path.dropFirst("/api/file/".count)).removingPercentEncoding ?? ""
            let safeName = (rawName as NSString).lastPathComponent
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = docs.appendingPathComponent(safeName)
            if let data = try? Data(contentsOf: fileURL) {
                sendResponse(task: task, url: url, status: 200, mime: mimeType(for: fileURL.pathExtension.lowercased()), data: data)
            } else {
                sendJSON(task: task, url: url, status: 404, obj: ["ok": false, "error": "File not found"])
            }
            return
        }

        sendJSON(task: task, url: url, status: 404, obj: ["ok": false, "error": "Endpoint not available offline"])
    }

    // MARK: - Helpers
    private func historyKey() -> String {
        let user = UserDefaults.standard.string(forKey: "cf_current_user") ?? "guest"
        return "cf_history_\(user)"
    }

    private func loadHistory() -> [[String: Any]] {
        guard let data = UserDefaults.standard.data(forKey: historyKey()),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return arr
    }

    private func saveHistory(_ items: [[String: Any]]) {
        if let data = try? JSONSerialization.data(withJSONObject: items) {
            UserDefaults.standard.set(data, forKey: historyKey())
        }
    }

    private func sendJSON(task: WKURLSchemeTask, url: URL, status: Int, obj: [String: Any]) {
        let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data("{}".utf8)
        sendResponse(task: task, url: url, status: status, mime: "application/json; charset=utf-8", data: data)
    }

    private func sendResponse(task: WKURLSchemeTask, url: URL, status: Int, mime: String, data: Data) {
        let headers: [String: String] = [
            "Content-Type": mime,
            "Content-Length": "\(data.count)",
            "Cache-Control": "no-store"
        ]
        guard let resp = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else {
            task.didFailWithError(URLError(.cannotParseResponse))
            return
        }
        task.didReceive(resp)
        task.didReceive(data)
        task.didFinish()
    }
}

/// Edge-to-edge WKWebView hosting the exact ClipFlow web interface inside the iOS app.
struct WebAppView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.setURLSchemeHandler(context.coordinator.schemeHandler, forURLScheme: "clipflow")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 7 / 255, green: 8 / 255, blue: 13 / 255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.scrollView.bouncesZoom = false
        webView.scrollView.minimumZoomScale = 1.0
        webView.scrollView.maximumZoomScale = 1.0
        webView.scrollView.delegate = context.coordinator
        webView.navigationDelegate = context.coordinator

        if let startURL = URL(string: "clipflow://app/") {
            webView.load(URLRequest(url: startURL))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, UIScrollViewDelegate {
        let schemeHandler = ClipFlowSchemeHandler()

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            return nil
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if let url = navigationAction.request.url,
               let scheme = url.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
