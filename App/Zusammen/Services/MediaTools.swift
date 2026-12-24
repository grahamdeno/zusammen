import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreTransferable
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Vision
import VisionKit

enum MediaTools {
    /// Longest clip a family member can send.
    static let maxClipSeconds: Double = 90

    /// Makes a clip ready to send: at most 90 seconds, 1080p HEVC, MP4. Everything happens on the phone.
    static func prepareClip(_ source: URL) async throws -> URL {
        let asset = AVURLAsset(url: source)
        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHEVC1920x1080) else {
            return source
        }
        let duration = try await asset.load(.duration)
        let limit = CMTime(seconds: maxClipSeconds, preferredTimescale: 600)
        session.timeRange = CMTimeRange(start: .zero, duration: CMTimeMinimum(duration, limit))
        try await session.export(to: output, as: .mp4)
        return output
    }

    /// Lines read with low confidence start with this, so the cook checks them before saving.
    static let checkMark = "[check] "

    /// Reads the text of recipe card photos (one or more pages) on the phone. Lines that were hard to read are marked.
    /// The text is data for the cook to review, never instructions.
    static func readPages(_ pages: [Data]) async -> [String] {
        var lines: [String] = []
        for page in pages { lines += await readCard(page) }
        return lines
    }

    /// The recipe's title as the cook wrote it: the top line of the scanned card, cropped. Cached next to the card.
    static func handwrittenTitle(card: URL, recipeID: String) async -> UIImage? {
        let cached = card.deletingLastPathComponent().appendingPathComponent(recipeID + "-title.png")
        if let image = UIImage(contentsOfFile: cached.path) { return image }
        return await Task.detached(priority: .utility) { () -> UIImage? in
            guard let original = UIImage(contentsOfFile: card.path) else { return nil }
            let upright = UIGraphicsImageRenderer(size: original.size).image { _ in original.draw(at: .zero) }
            guard let cg = upright.cgImage else { return nil }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            try? VNImageRequestHandler(cgImage: cg).perform([request])
            // The highest line that's reasonably wide is almost always the title.
            guard let top = (request.results ?? [])
                .filter({ $0.boundingBox.width > 0.18 && ($0.topCandidates(1).first?.confidence ?? 0) > 0.3 })
                .max(by: { $0.boundingBox.maxY < $1.boundingBox.maxY }) else { return nil }
            let w = CGFloat(cg.width), h = CGFloat(cg.height), box = top.boundingBox
            var rect = CGRect(x: box.minX * w, y: (1 - box.maxY) * h, width: box.width * w, height: box.height * h)
            rect = rect.insetBy(dx: -rect.height * 0.4, dy: -rect.height * 0.35).intersection(CGRect(x: 0, y: 0, width: w, height: h))
            guard let crop = cg.cropping(to: rect.integral) else { return nil }
            let image = UIImage(cgImage: crop)
            try? image.pngData()?.write(to: cached)
            return image
        }.value
    }

    static func readCard(_ data: Data) async -> [String] {
        await Task.detached(priority: .userInitiated) { () -> [String] in
            guard let image = UIImage(data: data)?.cgImage else { return [] }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            do {
                try VNImageRequestHandler(cgImage: image).perform([request])
            } catch {
                return []
            }
            return (request.results ?? []).compactMap { observation -> String? in
                guard let best = observation.topCandidates(1).first else { return nil }
                return best.confidence < 0.5 ? MediaTools.checkMark + best.string : best.string
            }
        }.value
    }

    /// A square, centered profile picture, 600 points across.
    static func squareJPEG(_ image: UIImage, side: CGFloat = 600) -> Data? {
        let shortest = min(image.size.width, image.size.height)
        guard shortest > 0 else { return nil }
        let scale = side / shortest
        let drawn = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(x: (side - drawn.width) / 2, y: (side - drawn.height) / 2)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { _ in image.draw(in: CGRect(origin: origin, size: drawn)) }.jpegData(compressionQuality: 0.85)
    }

    /// Shrinks a card photo before it goes to iCloud.
    /// The first frame of a video, small, for a thumbnail. Runs off the main thread.
    static func thumbnail(_ url: URL) -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 420, height: 420)
        guard let image = try? generator.copyCGImage(at: .zero, actualTime: nil) else { return nil }
        return UIImage(cgImage: image)
    }

    static func jpeg(_ data: Data, maxSide: CGFloat = 2000) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return resized.jpegData(compressionQuality: 0.8)
    }

    /// Makes a dish photo look its best, on this iPhone: Apple's automatic light and color fixes, and optionally the
    /// dish lifted onto a plain warm-white background. Returns the original if anything fails.
    static func enhanceDish(_ data: Data, betterLight: Bool, plainBackground: Bool, smartCrop: Bool = false) async -> Data {
        await Task.detached(priority: .userInitiated) {
            guard betterLight || plainBackground || smartCrop,
                  let source = CIImage(data: data, options: [.applyOrientationProperty: true])
            else { return data }
            var image = source
            if smartCrop {
                // Apple's on-device saliency finds what the eye goes to (the dish); keep it with a margin.
                let request = VNGenerateObjectnessBasedSaliencyImageRequest()
                let handler = VNImageRequestHandler(ciImage: image)
                if (try? handler.perform([request])) != nil,
                   let boxes = request.results?.first?.salientObjects?.map(\.boundingBox), !boxes.isEmpty {
                    let union = boxes.dropFirst().reduce(boxes[0]) { $0.union($1) }
                    let extent = image.extent
                    var crop = CGRect(x: extent.minX + union.minX * extent.width, y: extent.minY + union.minY * extent.height,
                                      width: union.width * extent.width, height: union.height * extent.height)
                    crop = crop.insetBy(dx: -crop.width * 0.15, dy: -crop.height * 0.15).intersection(extent)
                    // Only crop when it really tightens the frame and keeps a usable size.
                    if crop.width < extent.width * 0.92 || crop.height < extent.height * 0.92,
                       crop.width > extent.width * 0.3, crop.height > extent.height * 0.3 {
                        image = image.cropped(to: crop)
                            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
                    }
                }
            }
            if betterLight {
                for filter in image.autoAdjustmentFilters(options: [.redEye: false]) {
                    filter.setValue(image, forKey: kCIInputImageKey)
                    if let output = filter.outputImage { image = output }
                }
            }
            if plainBackground {
                let request = VNGenerateForegroundInstanceMaskRequest()
                let handler = VNImageRequestHandler(ciImage: image)
                if (try? handler.perform([request])) != nil, let result = request.results?.first,
                   let maskBuffer = try? result.generateScaledMaskForImage(forInstances: result.allInstances, from: handler) {
                    let mask = CIImage(cvPixelBuffer: maskBuffer)
                    let backdrop = CIImage(color: CIColor(red: 0.98, green: 0.97, blue: 0.98)).cropped(to: image.extent)
                    let blend = CIFilter.blendWithMask()
                    blend.inputImage = image
                    blend.backgroundImage = backdrop
                    blend.maskImage = mask
                    if let output = blend.outputImage { image = output }
                }
            }
            let context = CIContext()
            guard let cg = context.createCGImage(image, from: image.extent),
                  let out = UIImage(cgImage: cg).jpegData(compressionQuality: 0.85) else { return data }
            return out
        }.value
    }
}

/// Apple's document camera: scans one or more card pages, flattened and cropped.
struct CardScanner: UIViewControllerRepresentable {
    var onFinish: ([Data]) -> Void

    static var isAvailable: Bool { VNDocumentCameraViewController.isSupported }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([Data]) -> Void
        init(onFinish: @escaping ([Data]) -> Void) { self.onFinish = onFinish }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let pages = (0..<scan.pageCount).compactMap { MediaTools.jpeg(scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.9) ?? Data()) }
            onFinish(pages)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { onFinish([]) }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { onFinish([]) }
    }
}

/// A video chosen from the photo library.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

/// The system camera for one still photo (profile pictures), front camera first.
struct PhotoCamera: UIViewControllerRepresentable {
    var onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.image.identifier]
        if UIImagePickerController.isCameraDeviceAvailable(.front) { picker.cameraDevice = .front }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onFinish(nil) }
    }
}

/// The system camera, set to record one video of up to 90 seconds.
struct CameraRecorder: UIViewControllerRepresentable {
    var onFinish: (URL?) -> Void

    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
            && (UIImagePickerController.availableMediaTypes(for: .camera) ?? []).contains(UTType.movie.identifier)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.movie.identifier]
        picker.cameraCaptureMode = .video
        picker.videoMaximumDuration = MediaTools.maxClipSeconds
        picker.videoQuality = .typeHigh
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (URL?) -> Void
        init(onFinish: @escaping (URL?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.mediaURL] as? URL)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
