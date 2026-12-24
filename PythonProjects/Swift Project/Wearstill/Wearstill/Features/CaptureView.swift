@preconcurrency import AVFoundation
import SwiftUI
import Vision
import WearstillVision

struct CaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let onPhoto: (Data) -> Void
    @State private var camera = Camera()
    @State private var countdown: Int?
    @State private var timer: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch camera.state {
            case .denied:
                message("Wearstill needs the camera to photograph your outfit.", button: "Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
            case .unavailable: message("No camera is available here. Choose a photo instead.", button: "Close") { dismiss() }
            case .starting: ProgressView().tint(.white)
            case .running:
                CameraPreview(session: camera.session).ignoresSafeArea()
                    .overlay { RoundedRectangle(cornerRadius: 90).strokeBorder(.white.opacity(camera.advice == nil ? 0.8 : 0.3), lineWidth: 1).padding(.horizontal, 70).padding(.vertical, 90).allowsHitTesting(false).accessibilityHidden(true) }
                VStack {
                    Text(countdown.map { "\($0)" } ?? camera.advice ?? "Looks good").font(countdown == nil ? .headline : .system(size: 72, design: .serif))
                        .padding(.horizontal, 16).padding(.vertical, 10).background(.black.opacity(0.55), in: .capsule).padding(.top, 56)
                    Spacer()
                    HStack {
                        Button { camera.flip() } label: { Image(systemName: "arrow.triangle.2.circlepath.camera").frame(width: 60, height: 60) }.accessibilityLabel("Switch camera")
                        Spacer()
                        Button { shoot(after: 0) } label: { Circle().fill(.white).frame(width: 72, height: 72).overlay { Circle().stroke(.black.opacity(0.7), lineWidth: 2).padding(5) } }.accessibilityLabel("Take photo")
                        Spacer()
                        Button { shoot(after: 5) } label: { Image(systemName: "timer").frame(width: 60, height: 60) }.accessibilityLabel("Take photo in 5 seconds")
                    }
                    .font(.title2).padding(.horizontal, 30).padding(.bottom, 20).disabled(countdown != nil)
                }
            }
            VStack { HStack { Spacer(); Button { dismiss() } label: { Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44).background(.black.opacity(0.55), in: .circle) }.accessibilityLabel("Close") }; Spacer() }.padding()
        }
        .foregroundStyle(.white)
        .statusBarHidden()
        .task { await camera.start() }
        .onDisappear { timer?.cancel(); camera.stop() }
        .onChange(of: camera.advice) { _, a in if let a { AccessibilityNotification.Announcement(a).post() } }
    }

    private func shoot(after seconds: Int) {
        timer = Task {
            for s in stride(from: seconds, to: 0, by: -1) { countdown = s; try? await Task.sleep(for: .seconds(1)); if Task.isCancelled { return } }
            countdown = nil
            if let d = await camera.capture() { onPhoto(d); dismiss() }
        }
    }

    private func message(_ t: String, button: String, _ action: @escaping () -> Void) -> some View {
        VStack(spacing: 20) { Text(t).multilineTextAlignment(.center); Button(button, action: action).buttonStyle(PrimaryButtonStyle()) }.padding(40)
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    final class View: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
    func makeUIView(context: Context) -> View { let v = View(); v.preview.session = session; v.preview.videoGravity = .resizeAspect; return v }
    func updateUIView(_ v: View, context: Context) {}
}

@MainActor @Observable
final class Camera {
    enum State { case starting, running, denied, unavailable }
    private(set) var state = State.starting
    private(set) var advice: String? = "Step back until your whole outfit is in view."
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput(), video = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "wearstill.camera")
    private var front = false
    private var delegate: PhotoDelegate?
    @ObservationIgnored private var watcher: PoseWatcher?

    func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else { state = .denied; return }
        let w = PoseWatcher { [weak self] a in Task { @MainActor in self?.advice = a } }
        watcher = w
        video.alwaysDiscardsLateVideoFrames = true; video.setSampleBufferDelegate(w, queue: DispatchQueue(label: "wearstill.pose"))
        session.beginConfiguration(); session.sessionPreset = .photo
        guard setInput(), session.canAddOutput(output), session.canAddOutput(video) else { session.commitConfiguration(); state = .unavailable; return }
        session.addOutput(output); session.addOutput(video); orient(); session.commitConfiguration()
        let s = session; queue.async { s.startRunning() }
        state = .running
    }

    func stop() { let s = session; queue.async { s.stopRunning() } }

    func flip() { front.toggle(); session.beginConfiguration(); if !setInput() { front.toggle(); _ = setInput() }; orient(); session.commitConfiguration() }

    private func setInput() -> Bool {
        guard let d = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back), let i = try? AVCaptureDeviceInput(device: d) else { return false }
        session.inputs.forEach(session.removeInput)
        guard session.canAddInput(i) else { return false }
        session.addInput(i); return true
    }

    private func orient() {
        for o in [output, video] as [AVCaptureOutput] {
            guard let c = o.connection(with: .video) else { continue }
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            // Photos are saved as others see you, so logos read correctly.
            c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = false
        }
    }

    func capture() async -> Data? {
        await withCheckedContinuation { c in
            let d = PhotoDelegate { c.resume(returning: $0) }
            delegate = d; output.capturePhoto(with: AVCapturePhotoSettings(), delegate: d)
        }
    }
}

private final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    let done: @Sendable (Data?) -> Void
    init(done: @escaping @Sendable (Data?) -> Void) { self.done = done }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) { done(error == nil ? photo.fileDataRepresentation() : nil) }
}

/// Reads the live picture about three times a second and says what would improve the photo.
private final class PoseWatcher: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let report: @Sendable (String?) -> Void
    private var last = CFAbsoluteTime(0), shown: String?? = nil
    init(report: @escaping @Sendable (String?) -> Void) { self.report = report }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CFAbsoluteTimeGetCurrent()
        guard now - last > 0.33, let image = CMSampleBufferGetImageBuffer(buffer) else { return }
        last = now
        let request = VNDetectHumanBodyPoseRequest()
        try? VNImageRequestHandler(cvPixelBuffer: image).perform([request])
        let size = CGSize(width: CVPixelBufferGetWidth(image), height: CVPixelBufferGetHeight(image))
        let exif = CMGetAttachment(buffer, key: "{Exif}" as CFString, attachmentModeOut: nil) as? [String: Any]
        let bright = (exif?["BrightnessValue"] as? Double).map { Float(max(0, min(0.9, ($0 + 3) / 10))) }
        let advice: String?
        if let o = request.results?.first { advice = CaptureAdvice.check(pose: PersonAnalyzer.pose(from: o, size: size), size: size, brightness: bright).first?.message }
        else { advice = "Step into the frame." }
        if shown != .some(advice) { shown = .some(advice); report(advice) }
    }
}
