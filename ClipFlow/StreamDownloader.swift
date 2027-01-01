import Foundation

/// Downloads direct media URLs straight onto the iPhone with real-time progress, speed, and ETA.
final class StreamDownloader: NSObject, URLSessionDownloadDelegate {
    typealias ProgressHandler = (_ percent: Double, _ speedText: String, _ etaText: String) -> Void

    private var onProgress: ProgressHandler?
    private var continuation: CheckedContinuation<URL, Error>?
    private var targetURL: URL?
    private var startTime: Date = Date()
    private var session: URLSession?

    func download(
        from remoteURL: URL,
        saveAs filename: String,
        onProgress: @escaping ProgressHandler
    ) async throws -> URL {
        self.onProgress = onProgress
        self.startTime = Date()

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.targetURL = docs.appendingPathComponent(filename)

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 300
        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        self.session = session

        return try await withCheckedThrowingContinuation { cont in
            self.continuation = cont
            var req = URLRequest(url: remoteURL)
            req.setValue(
                "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
                forHTTPHeaderField: "User-Agent"
            )
            session.downloadTask(with: req).resume()
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let elapsed = max(0.1, Date().timeIntervalSince(startTime))
        let speedBps = Double(totalBytesWritten) / elapsed
        let speedMB = speedBps / (1024.0 * 1024.0)
        let speedStr = speedMB >= 1.0
            ? String(format: "%.1f MB/s", speedMB)
            : String(format: "%.0f KB/s", speedBps / 1024.0)

        var pct = 0.0
        var etaStr = ""
        if totalBytesExpectedToWrite > 0 {
            pct = min(99.0, max(1.0, (Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)) * 100.0))
            let remaining = max(0, totalBytesExpectedToWrite - totalBytesWritten)
            if speedBps > 100 {
                let sec = Int(Double(remaining) / speedBps)
                etaStr = sec >= 60 ? "\(sec / 60)m \(sec % 60)s" : "\(sec)s"
            }
        } else {
            pct = min(90.0, Double(totalBytesWritten) / (1024.0 * 1024.0) * 12.0)
        }

        Task { @MainActor in
            self.onProgress?(pct, speedStr, etaStr)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let dest = targetURL else {
            continuation?.resume(throwing: URLError(.cannotCreateFile))
            continuation = nil
            return
        }
        do {
            if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: location, to: dest)
            continuation?.resume(returning: dest)
        } catch {
            continuation?.resume(throwing: error)
        }
        continuation = nil
        session.finishTasksAndInvalidate()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            continuation?.resume(throwing: error)
            continuation = nil
            session.finishTasksAndInvalidate()
        }
    }
}
