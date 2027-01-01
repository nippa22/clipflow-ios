import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let tempDir = FileManager.default.temporaryDirectory
            let ext = received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension
            let copy = tempDir.appendingPathComponent("clipflow_pick_\(UUID().uuidString.prefix(8)).\(ext)")
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

final class IOSEnhancerEngine {
    enum EnhanceError: LocalizedError {
        case noVideoTrack
        case exportFailed(String)

        var errorDescription: String? {
            switch self {
            case .noVideoTrack:
                return "Selected file does not contain a readable video track."
            case .exportFailed(let msg):
                return msg
            }
        }
    }

    static func enhanceVideo(
        sourceURL: URL,
        preset: EnhancePreset,
        strength: EnhanceStrength,
        fpsChoice: EnhanceFps,
        onProgress: @escaping @MainActor (Double, String) -> Void
    ) async throws -> EnhanceResult {
        await onProgress(4, "Analyzing video...")
        let origSize = (try? FileManager.default.attributesOfItem(atPath: sourceURL.path)[.size] as? Int64) ?? 0

        let asset = AVURLAsset(url: sourceURL)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = tracks.first else {
            throw EnhanceError.noVideoTrack
        }

        let naturalSize = try await videoTrack.load(.naturalSize)
        let preferredTransform = try await videoTrack.load(.preferredTransform)
        let nominalFps = try await videoTrack.load(.nominalFrameRate)

        let transformed = naturalSize.applying(preferredTransform)
        let srcW = max(2.0, abs(transformed.width))
        let srcH = max(2.0, abs(transformed.height))
        let isVertical = srcH > srcW

        let targetShortEdge: CGFloat
        switch preset {
        case .tiktok, .whatsapp:
            targetShortEdge = min(1080.0, min(srcW, srcH))
        case .qhd2k:
            targetShortEdge = 1440.0
        case .uhd4k:
            targetShortEdge = 2160.0
        }

        let scaleRatio = targetShortEdge / min(srcW, srcH)
        let outW = evenInt(srcW * scaleRatio)
        let outH = evenInt(srcH * scaleRatio)
        let renderSize = CGSize(width: outW, height: outH)

        let targetFps: Int32
        switch fpsChoice {
        case .fps120:
            targetFps = 120
        case .fps60:
            targetFps = 60
        case .orig:
            let rounded = Int32(nominalFps.rounded())
            targetFps = rounded > 0 ? rounded : 30
        }

        let sharpenIntensity: Float
        let contrast: Float
        let saturation: Float
        let brightness: Float
        switch strength {
        case .natural:
            sharpenIntensity = 0.35
            contrast = 1.03
            saturation = 1.05
            brightness = 0.0
        case .crisp:
            sharpenIntensity = 0.65
            contrast = 1.06
            saturation = 1.10
            brightness = 0.01
        case .vivid:
            sharpenIntensity = 0.90
            contrast = 1.10
            saturation = 1.18
            brightness = 0.01
        }

        let composition = try await AVMutableVideoComposition.videoComposition(with: asset) { request in
            var img = request.sourceImage.clampedToExtent()

            // Lanczos high-quality scaling to target 1080p / 2K / 4K dimensions
            let curExtent = request.sourceImage.extent
            if curExtent.width > 0 && abs(curExtent.width - renderSize.width) > 1.0 {
                let scaleFilter = CIFilter.lanczosScaleTransform()
                scaleFilter.inputImage = img
                scaleFilter.scale = Float(renderSize.width / curExtent.width)
                scaleFilter.aspectRatio = Float((renderSize.height / renderSize.width) / (curExtent.height / curExtent.width))
                if let scaled = scaleFilter.outputImage {
                    img = scaled
                }
            }

            // Crisp detail sharpening (anti-blur for TikTok & WhatsApp compression)
            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = img
            unsharp.radius = 1.8
            unsharp.intensity = sharpenIntensity
            if let sharpened = unsharp.outputImage {
                img = sharpened
            }

            // Subtle contrast & color pop
            let color = CIFilter.colorControls()
            color.inputImage = img
            color.contrast = contrast
            color.saturation = saturation
            color.brightness = brightness
            if let colored = color.outputImage {
                img = colored
            }

            let cropRect = CGRect(origin: .zero, size: renderSize)
            request.finish(with: img.cropped(to: cropRect), context: nil)
        }

        composition.renderSize = renderSize
        composition.frameDuration = CMTime(value: 1, timescale: targetFps)

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fpsTag = fpsChoice == .orig ? "OrigFPS" : "\(targetFps)fps"
        let outName = "ClipFlow_\(preset.badge)_\(fpsTag)_\(Int(Date().timeIntervalSince1970) % 100_000).mp4"
        let outURL = docs.appendingPathComponent(outName)
        try? FileManager.default.removeItem(at: outURL)

        let exportPreset = (preset == .whatsapp) ? AVAssetExportPreset1920x1080 : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: asset, presetName: exportPreset) else {
            throw EnhanceError.exportFailed("Unable to create iOS video export session.")
        }
        session.outputURL = outURL
        session.outputFileType = .mp4
        session.shouldOptimizeForNetworkUse = true
        session.videoComposition = composition

        await onProgress(10, "Mastering \(preset.badge) · \(fpsTag)...")

        let exportTask = Task.detached {
            await session.export()
        }

        while !exportTask.isCancelled {
            let status = session.status
            if status == .completed || status == .failed || status == .cancelled {
                break
            }
            let pct = max(10.0, min(96.0, Double(session.progress) * 86.0 + 10.0))
            await onProgress(pct, "Rendering \(preset.badge) · \(fpsTag)...")
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        await exportTask.value

        guard session.status == .completed else {
            throw EnhanceError.exportFailed(session.error?.localizedDescription ?? "Video mastering failed.")
        }

        await onProgress(98, "Saving to iPhone Photos...")
        try await PhotosSaver.saveVideoToPhotos(fileURL: outURL)
        await onProgress(100, "Complete!")

        let outSize = (try? FileManager.default.attributesOfItem(atPath: outURL.path)[.size] as? Int64) ?? 0
        return EnhanceResult(
            outputURL: outURL,
            originalSizeLabel: formatBytes(origSize),
            outputSizeLabel: formatBytes(outSize),
            summaryLabel: "\(preset.badge) · \(fpsTag)",
            savedDestination: "Photos & Files → ClipFlow"
        )
    }

    private static func evenInt(_ value: CGFloat) -> CGFloat {
        let i = max(2, Int(value.rounded()))
        return CGFloat(i % 2 == 0 ? i : i + 1)
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "—" }
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1.0 { return String(format: "%.1f MB", mb) }
        return String(format: "%.0f KB", Double(bytes) / 1024.0)
    }
}
