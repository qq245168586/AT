import AVFoundation
import SwiftUI
import UIKit
import Vision

// Session configuration and recording run on sessionQueue. Vision state runs on frameQueue.
final class SetVideoCamera: NSObject, ObservableObject, @unchecked Sendable {
    enum Status: Equatable {
        case loading, ready, recording, finishing, unavailable(String)
    }

    @Published private(set) var status = Status.loading
    @Published private(set) var joints: JointPositions = [:]
    @Published private(set) var aspectRatio: CGFloat = 9.0 / 16.0
    @Published private(set) var finishedClip: URL?
    @Published private(set) var barbellDetection = LiveBarbellDetection()

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: AppIdentifier.sessionQueue)
    private let frameQueue = DispatchQueue(label: AppIdentifier.poseQueue)
    private let movie = AVCaptureMovieFileOutput()
    private let detector = TrainingPose()
    private var lastAnalysis = Double.zero
    private let detectPose: Bool
    private let detectBarbell: Bool
    private lazy var barbellTracker = LiveBarbellTracker()
    private let maximumDuration: Double

    init(detectPose: Bool = true, detectBarbell: Bool = false, maximumDuration: Double = 30) {
        self.detectPose = detectPose
        self.detectBarbell = detectBarbell
        self.maximumDuration = maximumDuration
        super.init()
    }

    @MainActor
    func start() async {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        guard !Task.isCancelled else { return }
        guard granted else {
            status = .unavailable(AppStrings.Camera.permissionDenied)
            return
        }

        sessionQueue.async { [self] in
            guard configure() else {
                DispatchQueue.main.async { self.status = .unavailable(AppStrings.Camera.unsupported) }
                return
            }
            session.startRunning()
            let isRunning = session.isRunning
            DispatchQueue.main.async {
                self.status = isRunning ? .ready : .unavailable(AppStrings.Camera.startFailed)
            }
        }
    }

    func stop() {
        sessionQueue.async { [self] in
            session.stopRunning()
        }
    }

    func toggleRecording() {
        switch status {
        case .ready:
            guard !detectBarbell || barbellDetection.isLocked else { return }
            status = .recording
            sessionQueue.async { [self] in
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension(AppIdentifier.movieExtension)
                movie.startRecording(to: url, recordingDelegate: self)
            }
        case .recording:
            status = .finishing
            sessionQueue.async { [self] in movie.stopRecording() }
        default:
            break
        }
    }

    func refocusBarbell(near point: CGPoint) {
        guard detectBarbell else { return }
        frameQueue.async { [self] in
            barbellTracker.reset(near: point)
            DispatchQueue.main.async {
                self.barbellDetection = LiveBarbellDetection()
            }
        }
    }

    private func configure() -> Bool {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return false }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.hd1280x720) {
            session.sessionPreset = .hd1280x720
        }
        session.addInput(input)

        guard session.canAddOutput(movie) else { return false }
        session.addOutput(movie)
        movie.maxRecordedDuration = CMTime(seconds: maximumDuration, preferredTimescale: 600)
        if let connection = movie.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        if detectPose || detectBarbell {
            let frames = AVCaptureVideoDataOutput()
            guard session.canAddOutput(frames) else { return false }
            session.addOutput(frames)
            frames.alwaysDiscardsLateVideoFrames = true
            frames.setSampleBufferDelegate(self, queue: frameQueue)
            if let connection = frames.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
        return true
    }
}

extension SetVideoCamera: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        let successful = error == nil ||
            (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool == true
        DispatchQueue.main.async {
            if successful {
                self.finishedClip = outputFileURL
                self.status = .ready
            } else {
                try? FileManager.default.removeItem(at: outputFileURL)
                self.status = .unavailable(AppStrings.Camera.saveFailed)
            }
        }
    }
}

extension SetVideoCamera: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        guard let image = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        if detectBarbell {
            if let update = autoreleasepool(invoking: { barbellTracker.process(image, at: time) }) {
                DispatchQueue.main.async {
                    self.barbellDetection = update
                }
            }
            return
        }
        guard time - lastAnalysis >= PoseTimeline.interval else { return }
        lastAnalysis = time

        let handler = VNImageRequestHandler(cvPixelBuffer: image)
        let points = detector.detect(in: handler)
        let ratio = CGFloat(CVPixelBufferGetWidth(image)) / CGFloat(CVPixelBufferGetHeight(image))
        DispatchQueue.main.async {
            self.joints = points
            self.aspectRatio = ratio
        }
    }
}

struct TrainingCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> Preview {
        let view = Preview()
        view.preview.session = session
        view.preview.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ uiView: Preview, context: Context) {
        uiView.setNeedsLayout()
    }

    final class Preview: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

        var preview: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if let connection = preview.connection, connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }
}

struct SetVideoCapture: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera: SetVideoCamera
    @State private var showsPose = true
    let poseEnabled: Bool
    let maximumDuration: Double
    let onRecord: (URL) -> Void

    init(poseEnabled: Bool = true, maximumDuration: Double = 30, onRecord: @escaping (URL) -> Void) {
        self.poseEnabled = poseEnabled
        self.maximumDuration = maximumDuration
        self.onRecord = onRecord
        _camera = StateObject(wrappedValue: SetVideoCamera(
            detectPose: poseEnabled, maximumDuration: maximumDuration
        ))
    }

    private var recording: Bool { camera.status == .recording }
    private var canClose: Bool { !recording && camera.status != .finishing }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button(AppStrings.Common.cancel) { dismiss() }
                    .disabled(!canClose)
                Spacer()
                if poseEnabled {
                    Toggle(AppStrings.Pose.lines, isOn: $showsPose)
                        .fixedSize()
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 20)

            ZStack {
                Color.black
                TrainingCameraPreview(session: camera.session)
                if poseEnabled && showsPose {
                    PoseOverlay(joints: camera.joints, aspectRatio: camera.aspectRatio)
                }
                if case let .unavailable(message) = camera.status {
                    Text(message)
                        .multilineTextAlignment(.center)
                        .padding(24)
                }
            }

            Text(recording
                ? AppStrings.Camera.recording(limit: Int(maximumDuration))
                : poseEnabled ? AppStrings.Camera.poseGuide : AppStrings.Camera.barbellGuide)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
            Button {
                camera.toggleRecording()
            } label: {
                Image(systemName: recording ? AppSymbol.stopFill : AppSymbol.recordCircle)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 64)
                    .background(DemoTheme.action, in: Circle())
            }
            .disabled(camera.status != .ready && !recording)
            .accessibilityLabel(recording ? AppStrings.Camera.stop : AppStrings.Camera.start)
        }
        .padding(.vertical, 12)
        .background(DemoTheme.canvas.ignoresSafeArea())
        .interactiveDismissDisabled(!canClose)
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: camera.finishedClip) { _, clip in
            guard let clip else { return }
            onRecord(clip)
            dismiss()
        }
    }
}
