import AVFoundation
import AVKit
import PhotosUI
import SwiftUI
import UIKit

/// Seconds recorded so far.
final class RecordClock: ObservableObject {
    @Published var elapsed: Double = 0
}

/// The time label while recording; the only part of the screen that follows the clock.
struct RecordTimeLabel: View {
    @ObservedObject var clock: RecordClock

    var body: some View {
        let s = Int(clock.elapsed)
        Text("\(s / 60):" + String(format: "%02d", s % 60) + " of 1:30")
            .font(.headline.monospacedDigit()).foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Theme.accentFill, in: Capsule())
    }
}

/// The record button with its ring following the clock.
struct ClockedRecordButton: View {
    @ObservedObject var clock: RecordClock
    let isRecording: Bool
    let action: () -> Void

    var body: some View {
        RecordButton(isRecording: isRecording, progress: clock.elapsed / MediaTools.maxClipSeconds, action: action)
    }
}

/// Runs the camera for Zusammen's own recorder: front camera first, one tap to start and stop, up to 90 seconds.
final class CameraModel: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate {
    enum State: Equatable { case starting, ready, recording, denied, unavailable }

    @Published var state: State = .starting
    /// The recording clock lives in its own object, watched only by the time label and the record ring, so the
    /// camera screen doesn't redraw ten times a second while recording (2026-12-20).
    let clock = RecordClock()
    var elapsed: Double {
        get { clock.elapsed }
        set { clock.elapsed = newValue }
    }
    @Published var recorded: URL?
    /// False when the microphone was refused: videos record without sound.
    @Published var hasMicrophone = true
    /// 1 is no zoom. Changed by sliding up and down on the screen, pinching, or the Zoom button.
    @Published private(set) var zoom: CGFloat = 1
    static let maxZoom: CGFloat = 5

    let session = AVCaptureSession()
    private let output = AVCaptureMovieFileOutput()
    private let queue = DispatchQueue(label: "zusammen.camera")
    private var position: AVCaptureDevice.Position = .front
    private var videoInput: AVCaptureDeviceInput?
    private var timer: Timer?

    func start() {
        Task {
            let video = await AVCaptureDevice.requestAccess(for: .video)
            let audio = await AVCaptureDevice.requestAccess(for: .audio)
            guard video else { await set(.denied); return }
            await MainActor.run { self.hasMicrophone = audio }
            queue.async { self.configure(withAudio: audio) }
        }
    }

    func stop() {
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
        timer?.invalidate()
    }

    private func configure(withAudio audio: Bool) {
        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.state = .unavailable }
            return
        }
        session.addInput(input)
        videoInput = input
        if audio, let mic = AVCaptureDevice.default(for: .audio), let micInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(micInput) {
            session.addInput(micInput)
        }
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.maxRecordedDuration = CMTime(seconds: MediaTools.maxClipSeconds, preferredTimescale: 600)
        }
        session.commitConfiguration()
        session.startRunning()
        DispatchQueue.main.async { self.state = .ready }
    }

    /// Sets the zoom straight away (no ramp), so it follows the finger. Works while recording.
    func setZoom(_ value: CGFloat) {
        let wanted = min(max(value, 1), Self.maxZoom)
        zoom = wanted
        queue.async {
            guard let device = self.videoInput?.device else { return }
            let target = min(wanted, device.activeFormat.videoMaxZoomFactor)
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = target
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func flip() {
        guard state == .ready else { return }
        zoom = 1
        queue.async {
            self.position = self.position == .front ? .back : .front
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: self.position),
                  let input = try? AVCaptureDeviceInput(device: device) else { return }
            self.session.beginConfiguration()
            if let old = self.videoInput { self.session.removeInput(old) }
            if self.session.canAddInput(input) {
                self.session.addInput(input)
                self.videoInput = input
            }
            self.session.commitConfiguration()
        }
    }

    func toggleRecording() {
        if state == .recording {
            queue.async { self.output.stopRecording() }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Recording stopped"))
            return
        }
        guard state == .ready else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
        queue.async {
            if let connection = self.output.connection(with: .video) {
                connection.isVideoMirrored = self.position == .front
                if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            }
            self.output.startRecording(to: url, recordingDelegate: self)
        }
        state = .recording
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        UIAccessibility.post(notification: .announcement, argument: "Recording")
        elapsed = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.elapsed = min(self.elapsed + 0.1, MediaTools.maxClipSeconds)
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        DispatchQueue.main.async {
            self.timer?.invalidate()
            self.state = .ready
            self.recorded = outputFileURL
        }
    }

    @MainActor private func set(_ state: State) { self.state = state }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}

/// Full-screen recorder in the style of a video walkie-talkie: see yourself, tap the big button, tap again to stop,
/// watch it back, send. Says who will see it before anything is sent.
struct RecorderView: View {
    let prompt: String
    let audience: String
    let onSend: (URL, String) -> Void
    let onCancel: () -> Void

    @StateObject private var camera = CameraModel()
    @State private var caption = ""
    @State private var libraryItem: PhotosPickerItem?
    @State private var zoomStart: CGFloat?
    @State private var pinchStart: CGFloat?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let recorded = camera.recorded {
                review(recorded)
            } else {
                capture
            }
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: libraryItem) { _, item in
            Task {
                if let movie = try? await item?.loadTransferable(type: PickedMovie.self) { camera.recorded = movie.url }
            }
        }
    }

    private var capture: some View {
        ZStack {
            switch camera.state {
            case .denied, .unavailable:
                VStack(spacing: 14) {
                    Text(camera.state == .denied ? "Zusammen needs the camera to record" : "No camera here")
                        .font(.heading(22)).foregroundStyle(.white)
                    Text(camera.state == .denied ? "Turn on Camera for Zusammen in Settings, or choose a video you already have." : "Choose a video you already have instead.")
                        .multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.85))
                    PhotosPicker("Choose a video", selection: $libraryItem, matching: .videos)
                        .buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
                }
                .padding(32)
            default:
                CameraPreview(session: camera.session).ignoresSafeArea()
                    .gesture(zoomGesture)
            }

            VStack {
                HStack(alignment: .top) {
                    Button { onCancel() } label: {
                        Text("Cancel").font(.headline).foregroundStyle(.white).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    Spacer()
                    VStack(spacing: 2) {
                        Text(prompt).font(.subheadline.bold()).multilineTextAlignment(.center).lineLimit(2)
                        if !camera.hasMicrophone {
                            Text("No sound: the microphone is off for Zusammen in Settings.")
                                .font(.caption.bold()).foregroundStyle(.white)
                        }
                        Text("\(audience) will see this").font(.caption)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 12))
                    Spacer()
                    Button { camera.flip() } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.title2).foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(.black.opacity(0.45), in: Circle())
                            .contentShape(Circle())
                    }
                        .disabled(camera.state != .ready)
                        .accessibilityLabel("Switch camera")
                }
                .padding(.horizontal, 16)

                Spacer()

                if camera.state == .ready || camera.state == .recording {
                    Button { camera.setZoom(camera.zoom > 1.05 ? 1 : 2) } label: {
                        Text(camera.zoom > 1.05 ? String(format: "%.1f×", camera.zoom) : "1×")
                            .font(.subheadline.bold().monospacedDigit()).foregroundStyle(.white)
                            .padding(.horizontal, 14).frame(minWidth: 56, minHeight: 44)
                            .background(.black.opacity(0.45), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .accessibilityLabel("Zoom, \(String(format: "%.1f", camera.zoom)) times")
                    .accessibilityHint("Slide up on the screen to zoom in, down to zoom out. Tap to switch between 1 and 2 times.")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: camera.setZoom(camera.zoom + 0.5)
                        case .decrement: camera.setZoom(camera.zoom - 0.5)
                        @unknown default: break
                        }
                    }
                    .padding(.bottom, 4)
                    if camera.state == .ready, camera.zoom <= 1.05 {
                        Text("Slide up or down to zoom").font(.caption).foregroundStyle(.white.opacity(0.85))
                    }
                    Color.clear.frame(height: 4)
                }

                if camera.state == .recording {
                    RecordTimeLabel(clock: camera.clock)
                }

                HStack {
                    PhotosPicker(selection: $libraryItem, matching: .videos) {
                        Text("Library").font(.headline).foregroundStyle(.white).frame(minWidth: 64, minHeight: 44)
                    }
                    .opacity(camera.state == .recording ? 0 : 1)
                    Spacer()
                    ClockedRecordButton(clock: camera.clock, isRecording: camera.state == .recording) { camera.toggleRecording() }
                        .disabled(camera.state != .ready && camera.state != .recording)
                    Spacer()
                    Color.clear.frame(width: 64, height: 44)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }

    /// Slide up to zoom in and down to zoom out, anywhere on the picture (also while recording), or pinch.
    private var zoomGesture: some Gesture {
        SimultaneousGesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    if zoomStart == nil { zoomStart = camera.zoom }
                    // About 250 points of travel doubles the zoom.
                    camera.setZoom((zoomStart ?? 1) * pow(2, -value.translation.height / 250))
                }
                .onEnded { _ in zoomStart = nil },
            MagnifyGesture()
                .onChanged { value in
                    if pinchStart == nil { pinchStart = camera.zoom }
                    camera.setZoom((pinchStart ?? 1) * value.magnification)
                }
                .onEnded { _ in pinchStart = nil })
    }

    private func review(_ url: URL) -> some View {
        VStack(spacing: 0) {
            LoopingPlayer(url: url).ignoresSafeArea(edges: .top)
            VStack(spacing: 12) {
                TextField("Add a caption (optional)", text: $caption, axis: .vertical)
                    .lineLimit(1...3)
                    .padding(12)
                    .foregroundStyle(Theme.ink)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                Text("\(audience) will see this.").font(.footnote).foregroundStyle(.white.opacity(0.85))
                HStack(spacing: 12) {
                    Button("Retake") { camera.recorded = nil; caption = "" }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Send") { onSend(url, caption.trimmed) }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(16)
            .background(Theme.accentDeep)
        }
    }

}

/// The big round record button with a ring that fills as the clip nears its limit.
struct RecordButton: View {
    let isRecording: Bool
    let progress: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(.white.opacity(0.35), lineWidth: 6)
                Circle().trim(from: 0, to: max(0.001, progress))
                    .stroke(Theme.ring, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                RoundedRectangle(cornerRadius: isRecording ? 8 : 40)
                    .fill(Theme.record)
                    .frame(width: isRecording ? 32 : 66, height: isRecording ? 32 : 66)
                    .animation(.easeOut(duration: 0.2), value: isRecording)
            }
            .frame(width: 84, height: 84)
            .contentShape(Circle())
        }
        .accessibilityLabel(isRecording ? String(localized: "Stop recording") : String(localized: "Start recording"))
    }
}

/// Plays a recorded clip on a loop for review.
struct LoopingPlayer: View {
    let url: URL
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    var body: some View {
        PlayerLayerView(player: player)
            .onAppear {
                let queue = AVQueuePlayer()
                looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
                player = queue
                queue.play()
            }
            .onDisappear { player?.pause() }
    }
}

/// A bare video surface (no system controls), filling its frame.
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer?

    final class LayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> LayerView {
        let view = LayerView()
        view.playerLayer.videoGravity = .resizeAspectFill
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ view: LayerView, context: Context) {
        view.playerLayer.player = player
    }
}
