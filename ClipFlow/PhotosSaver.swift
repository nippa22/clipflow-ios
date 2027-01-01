import Foundation
import Photos

enum PhotosSaver {
    enum SaveError: LocalizedError {
        case permissionDenied
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                return "Photos permission denied. Enable it in iPhone Settings → ClipFlow, or find the file in Files → On My iPhone → ClipFlow."
            case .failed(let msg):
                return msg
            }
        }
    }

    static func saveVideoToPhotos(fileURL: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw SaveError.permissionDenied
        }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL)
            }) { success, error in
                if success {
                    cont.resume()
                } else {
                    cont.resume(throwing: SaveError.failed(error?.localizedDescription ?? "Could not save video to Photos."))
                }
            }
        }
    }
}
