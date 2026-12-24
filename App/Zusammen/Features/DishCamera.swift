import AVFoundation
import CoreImage
import CoreMotion
import SwiftUI

/// A camera for the finished dish that helps before the photo is taken: a level for shots from above, a warning
/// when it's too dark or the phone is moving, and a short burst that keeps the sharpest frame. All on this iPhone.
struct DishCamera: View {
    var onFinish: (Data?) -> Void
    @StateObject private var camera = DishCameraModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreview(session: camera.session).ignoresSafeArea()

            if camera.access.isBlocked {
                blocked
            } else if camera.mode == .above {
                Circle()
                    .strokeBorder(camera.isLevel ? Color.white : Color.white.opacity(0.45),
                                  style: StrokeStyle(lineWidth: 3, dash: camera.isLevel ? [] : [10, 8]))
                    .frame(width: 260, height: 260)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 14) {
                HStack {
                    Button { camera.stop(); onFinish(nil) } label: {
                        Text("Cancel").font(.headline).foregroundStyle(.black).padding(.horizontal, 16).frame(minHeight: 44).background(.white.opacity(0.92), in: Capsule()).contentShape(Rectangle())
                    }
                    Spacer()
                }
                if camera.access.isBlocked { Spacer() } else { controls }
            }
            .padding(20)
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
    }

    /// No camera to use: say so, and how to turn it on, instead of a black screen with a shutter.
    private var blocked: some View {
        VStack(spacing: 14) {
            Text(camera.access == .denied ? String(localized: "Zusammen needs the camera to take a photo") : String(localized: "No camera here"))
                .font(.heading(22)).foregroundStyle(.white)
            Text(camera.access == .denied ? String(localized: "Turn on Camera for Zusammen in Settings, or tap Cancel and choose a photo you already have.")
                                          : String(localized: "Tap Cancel and choose a photo you already have."))
                .foregroundStyle(.white.opacity(0.85))
            if camera.access == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
            }
        }
        .multilineTextAlignment(.center)
        .padding(32)
    }

    @ViewBuilder private var controls: some View {
        Text(camera.hint)
            .font(.subheadline.bold()).foregroundStyle(.black)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(.white.opacity(0.92), in: Capsule())
            .accessibilityAddTraits(.updatesFrequently)
        Spacer()
        Picker("Angle", selection: $camera.mode) {
            Text("From above").tag(DishCameraModel.Mode.above)
            Text("From the side").tag(DishCameraModel.Mode.side)
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 260)
        .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 9))

        Button {
            Task {
                let data = await camera.captureSharpest()
                camera.stop()
                onFinish(data)
            }
        } label: {
            ZStack {
                Circle().stroke(.white, lineWidth: 4).frame(width: 78, height: 78)
                Circle().fill(camera.ready ? Color.white : Color.white.opacity(0.6)).frame(width: 64, height: 64)
                if camera.capturing { ProgressView().tint(.black) }
            }
        }
        .disabled(camera.capturing || camera.access != .ready)
        .accessibilityLabel("Take the photo")
        .accessibilityHint("Takes three quick photos and keeps the sharpest.")
        Text("Takes three quick photos and keeps the sharpest.")
            .font(.caption).foregroundStyle(.white)
    }
}

@MainActor
final class DishCameraModel: NSObject, ObservableObject {
    enum Mode: Hashable { case above, side }
    enum Access: Equatable {
        case starting, ready, denied, unavailable
        var isBlocked: Bool { self == .denied || self == .unavailable }
    }

    let session = AVCaptureSession()
    @Published var mode: Mode = .above
    @Published var isLevel = false
    @Published var isMoving = false
    @Published var isDark = false
    @Published var capturing = false
    @Published private(set) var access: Access = .starting

    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let motion = CMMotionManager()
    private let frameQueue = DispatchQueue(label: "dish-camera-frames")
    private let sessionQueue = DispatchQueue(label: "dish-camera-session")
    private var pending: [CheckedContinuation<Data?, Never>] = []
    nonisolated(unsafe) private var lastLightCheck = Date.distantPast
    nonisolated private static let context = CIContext(options: [.useSoftwareRenderer: false])

    var ready: Bool { !isMoving && !isDark && (mode == .side || isLevel) }

    var hint: String {
        if isDark { return String(localized: "Too dark. Move near a window, no flash.") }
        if isMoving { return String(localized: "Hold still.") }
        if mode == .above && !isLevel { return String(localized: "Hold the phone flat above the dish.") }
        return mode == .above ? String(localized: "Looks good. Fill the circle.") : String(localized: "Looks good. Get down to plate level.")
    }

    func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else { access = .denied; return }
        if session.inputs.isEmpty {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { access = .unavailable; return }
            session.beginConfiguration()
            session.sessionPreset = .photo
            session.addInput(input)
            if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.setSampleBufferDelegate(self, queue: frameQueue)
            if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
            session.commitConfiguration()
        }
        let session = self.session
        sessionQueue.async {
            session.startRunning()
            Task { @MainActor in self.access = .ready }
        }

        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            // Flat above the dish, screen up: gravity points out of the back of the phone.
            self.isLevel = data.gravity.z < -0.94
            let r = data.rotationRate
            self.isMoving = (r.x * r.x + r.y * r.y + r.z * r.z).squareRoot() > 0.5
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
        let session = self.session
        sessionQueue.async { if session.isRunning { session.stopRunning() } }
    }

    /// Three photos a moment apart; returns the sharpest.
    func captureSharpest() async -> Data? {
        capturing = true
        defer { capturing = false }
        var shots: [Data] = []
        for index in 0..<3 {
            if let data = await capture() { shots.append(data) }
            if index < 2 { try? await Task.sleep(for: .milliseconds(150)) }
        }
        return await Task.detached { shots.max { Self.sharpness($0) < Self.sharpness($1) } }.value
    }

    private func capture() async -> Data? {
        // Asking for a photo without a working camera stops the app.
        guard let connection = photoOutput.connection(with: .video), connection.isEnabled, connection.isActive else { return nil }
        return await withCheckedContinuation { continuation in
            pending.append(continuation)
            photoOutput.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    /// Average edge strength of a small copy of the photo: higher is sharper.
    nonisolated static func sharpness(_ data: Data) -> Double {
        guard let image = CIImage(data: data) else { return 0 }
        let scale = 320 / max(image.extent.width, 1)
        let small = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let edges = small.applyingFilter("CIEdges", parameters: [kCIInputIntensityKey: 1.0])
        return average(edges)
    }

    nonisolated static func average(_ image: CIImage) -> Double {
        let averaged = image.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: image.extent)])
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(averaged, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        return (0.299 * Double(pixel[0]) + 0.587 * Double(pixel[1]) + 0.114 * Double(pixel[2])) / 255
    }
}

extension DishCameraModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = photo.fileDataRepresentation()
        Task { @MainActor in
            guard !self.pending.isEmpty else { return }
            self.pending.removeFirst().resume(returning: data)
        }
    }
}

extension DishCameraModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard Date().timeIntervalSince(lastLightCheck) > 0.5, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastLightCheck = Date()
        let image = CIImage(cvPixelBuffer: buffer)
        let scale = 64 / max(image.extent.width, 1)
        let light = Self.average(image.transformed(by: CGAffineTransform(scaleX: scale, y: scale)))
        Task { @MainActor in self.isDark = light < 0.16 }
    }
}
