import AVFoundation
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ImportedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { file in
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(file.file.pathExtension)
            try FileManager.default.copyItem(at: file.file, to: destination)
            return Self(url: destination)
        }
    }
}

struct SetVideoScreen: View {
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise
    let set: Int
    var editable = true
    @Binding var clip: URL?

    @State private var offeredVideo: PhotosPickerItem?
    @State private var capturing = false
    @State private var showsSample = false
    @State private var importing = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            DemoPage {
                if showsSample {
                    SamplePoseReview()
                } else if let clip {
                    ClipReview(url: clip)
                        .id(clip)
                } else {
                    videoEmptyState
                }

                if editable {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        PrimaryAction(
                            title: clip == nil ? AppStrings.SetVideo.openCamera : AppStrings.SetVideo.retake,
                            symbol: AppSymbol.videoFill
                        ) {
                            capturing = true
                        }
                    } else {
                        Label(AppStrings.SetVideo.simulatorHint, systemImage: AppSymbol.infoCircle)
                            .font(.caption)
                            .foregroundStyle(DemoTheme.muted)
                    }

                    PhotosPicker(
                        selection: $offeredVideo,
                        matching: .videos,
                        preferredItemEncoding: .current
                    ) {
                        DemoRow(
                            title: importing ? AppStrings.SetVideo.importing : AppStrings.SetVideo.importVideo,
                            symbol: AppSymbol.photoOnRectangle,
                            chevron: true
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(importing)
                }

                if clip == nil && !showsSample {
                    Button {
                        showsSample = true
                    } label: {
                        DemoRow(title: AppStrings.SetVideo.showExample, symbol: AppSymbol.strength, chevron: true)
                    }
                    .buttonStyle(.plain)
                }

                if let error {
                    Label(error, systemImage: AppSymbol.exclamationmarkTriangle)
                        .font(.footnote)
                        .foregroundStyle(DemoTheme.warning)
                }

                if exercise == .clean {
                    Text(AppStrings.SetVideo.cleanReview)
                        .font(.footnote)
                        .foregroundStyle(DemoTheme.muted)
                }
            }
            .navigationTitle(AppStrings.SetVideo.title(set))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.SetVideo.back) { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $capturing) {
                SetVideoCapture { replaceClip(with: $0) }
            }
            .task(id: offeredVideo) {
                guard let offeredVideo else { return }
                await importClip(offeredVideo)
            }
        }
    }

    private var videoEmptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: AppSymbol.videoBadgePlus)
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(DemoTheme.accent)
            Text(AppStrings.SetVideo.prompt(set))
                .font(.headline)
            Text(AppStrings.SetVideo.guide)
                .font(.subheadline)
                .foregroundStyle(DemoTheme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(DemoTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private func importClip(_ item: PhotosPickerItem) async {
        importing = true
        error = nil
        var temporaryURL: URL?
        defer {
            if let temporaryURL {
                try? FileManager.default.removeItem(at: temporaryURL)
            }
            importing = false
        }

        do {
            guard let file = try await item.loadTransferable(type: ImportedMovie.self) else {
                error = AppStrings.SetVideo.unreadable
                return
            }
            temporaryURL = file.url
            try Task.checkCancellation()
            let asset = AVURLAsset(url: file.url)
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite, duration > 0, duration <= 30.1 else {
                error = AppStrings.SetVideo.tooLong
                return
            }
            try Task.checkCancellation()
            replaceClip(with: file.url)
            temporaryURL = nil
        } catch is CancellationError {
            return
        } catch {
            self.error = AppStrings.SetVideo.importFailed
        }
    }

    private func replaceClip(with newClip: URL) {
        if let clip {
            try? FileManager.default.removeItem(at: clip)
        }
        clip = newClip
        showsSample = false
        error = nil
    }
}

private struct ClipReview: View {
    let url: URL
    @State private var player = AVPlayer()
    @State private var observer: Any?
    @State private var timeline: PoseTimeline?
    @State private var duration = 0.0
    @State private var seconds = 0.0
    @State private var isPlaying = false
    @State private var speed: Float = 1
    @State private var showsPose = true
    @State private var dragging = false
    @State private var analysisStatus = AppStrings.Video.loading

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                Color.black
                PlayerSurface(player: player)
                if showsPose, let timeline {
                    PoseOverlay(
                        joints: timeline.frame(at: seconds),
                        aspectRatio: timeline.aspectRatio,
                        trail: timeline.wristTrail(at: seconds)
                    )
                }
            }
            .frame(height: 340)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14).strokeBorder(DemoTheme.line)
                    .allowsHitTesting(false)
            }

            Slider(value: $seconds, in: 0...max(duration, 0.1)) { editing in
                dragging = editing
                if !editing {
                    player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
                }
            }
            .accessibilityLabel(AppStrings.Video.progress)
            .disabled(duration == 0)

            HStack {
                Button(
                    isPlaying ? AppStrings.Video.pause : AppStrings.Video.play,
                    systemImage: isPlaying ? AppSymbol.pauseFill : AppSymbol.playFill
                ) {
                    togglePlayback()
                }
                .buttonStyle(.bordered)
                .disabled(duration == 0)
                Spacer()
                Button(speed == 1 ? AppStrings.Video.normalRate : AppStrings.Video.halfRate) {
                    speed = speed == 1 ? 0.5 : 1
                    if isPlaying { player.rate = speed }
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(speed == 1 ? AppStrings.Video.switchToHalf : AppStrings.Video.switchToNormal)
                Toggle(AppStrings.Pose.lines, isOn: $showsPose)
                    .font(.caption)
                    .fixedSize()
            }

            if showsPose, let timeline {
                jointAngles(timeline)
            }

            Text(analysisStatus)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
        }
        .task(id: url) {
            await loadMovie()
        }
        .onDisappear {
            player.pause()
            isPlaying = false
            if let observer {
                player.removeTimeObserver(observer)
                self.observer = nil
            }
        }
    }

    @ViewBuilder
    private func jointAngles(_ timeline: PoseTimeline) -> some View {
        let joints = timeline.frame(at: seconds)
        let ratio = timeline.aspectRatio
        let knee = TrainingPose.angle(joints, ratio: ratio, triplet: (.rightHip, .rightKnee, .rightAnkle))
            ?? TrainingPose.angle(joints, ratio: ratio, triplet: (.leftHip, .leftKnee, .leftAnkle))
        let elbow = TrainingPose.angle(joints, ratio: ratio, triplet: (.rightShoulder, .rightElbow, .rightWrist))
            ?? TrainingPose.angle(joints, ratio: ratio, triplet: (.leftShoulder, .leftElbow, .leftWrist))

        if knee != nil || elbow != nil {
            HStack(spacing: 16) {
                if let knee { Text(AppStrings.Pose.kneeAngle(knee)) }
                if let elbow { Text(AppStrings.Pose.elbowAngle(elbow)) }
                Spacer()
                Text(AppStrings.Pose.estimate)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(DemoTheme.muted)
        }
    }

    private func togglePlayback() {
        if isPlaying {
            player.pause()
        } else {
            if seconds >= duration - 0.1 {
                player.seek(to: .zero)
            }
            player.playImmediately(atRate: speed)
        }
        isPlaying.toggle()
    }

    private func loadMovie() async {
        let asset = AVURLAsset(url: url)
        do {
            let length = try await asset.load(.duration).seconds
            guard length.isFinite, length > 0, length <= 31 else {
                analysisStatus = AppStrings.SetVideo.invalidDuration
                return
            }
            try Task.checkCancellation()
            duration = length
            player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
            if observer == nil {
                observer = player.addPeriodicTimeObserver(
                    forInterval: CMTime(value: 1, timescale: 20), queue: .main
                ) { time in
                    guard !dragging else { return }
                    seconds = min(max(0, time.seconds), duration)
                    if seconds >= duration - 0.05 && player.rate == 0 {
                        isPlaying = false
                    }
                }
            }

            analysisStatus = AppStrings.Pose.analyzing
            let result = try await PoseTimeline.analyze(url, duration: length)
            try Task.checkCancellation()
            timeline = result
            analysisStatus = result.frames.contains { !$0.isEmpty }
                ? AppStrings.Pose.legend
                : AppStrings.Pose.noJoints
        } catch is CancellationError {
            return
        } catch {
            analysisStatus = AppStrings.Pose.analysisFailed
        }
    }
}

struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ uiView: Surface, context: Context) {
        uiView.playerLayer.player = player
    }

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }

        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

private struct SamplePoseReview: View {
    @State private var position = 0.0
    @State private var showsPose = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(AppStrings.Pose.example)
            ZStack {
                Color(white: 0.09)
                Canvas { context, size in
                    var grid = Path()
                    for index in 1...8 {
                        let x = size.width * CGFloat(index) / 9
                        grid.move(to: CGPoint(x: x, y: 0))
                        grid.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    for index in 1...6 {
                        let y = size.height * CGFloat(index) / 7
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(grid, with: .color(.white.opacity(0.08)), lineWidth: 1)
                }
                if showsPose {
                    PoseOverlay(
                        joints: pose(at: position),
                        aspectRatio: 1,
                        trail: (0...10).compactMap { step in
                            pose(at: max(0, position - Double(10 - step) * 0.045))[.rightWrist]
                        }
                    )
                }
            }
            .frame(height: 270)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            Slider(value: $position, in: 0...1)
                .accessibilityLabel(AppStrings.Pose.progress)
            Toggle(AppStrings.Pose.lines, isOn: $showsPose)
                .font(.subheadline)
            Text(AppStrings.Pose.exampleGuide)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
        }
    }

    private func pose(at position: Double) -> JointPositions {
        let first = [
            CGPoint(x: 0.50, y: 0.40), CGPoint(x: 0.56, y: 0.41),
            CGPoint(x: 0.40, y: 0.57), CGPoint(x: 0.47, y: 0.57),
            CGPoint(x: 0.52, y: 0.54), CGPoint(x: 0.59, y: 0.56),
            CGPoint(x: 0.56, y: 0.69), CGPoint(x: 0.64, y: 0.70),
            CGPoint(x: 0.49, y: 0.70), CGPoint(x: 0.56, y: 0.72),
            CGPoint(x: 0.45, y: 0.86), CGPoint(x: 0.54, y: 0.87)
        ]
        let finish = [
            CGPoint(x: 0.47, y: 0.35), CGPoint(x: 0.54, y: 0.36),
            CGPoint(x: 0.43, y: 0.54), CGPoint(x: 0.50, y: 0.54),
            CGPoint(x: 0.61, y: 0.43), CGPoint(x: 0.67, y: 0.44),
            CGPoint(x: 0.53, y: 0.35), CGPoint(x: 0.59, y: 0.35),
            CGPoint(x: 0.52, y: 0.70), CGPoint(x: 0.59, y: 0.72),
            CGPoint(x: 0.45, y: 0.86), CGPoint(x: 0.54, y: 0.87)
        ]
        let joints: [BodyJoint] = [
            .leftShoulder, .rightShoulder, .leftHip, .rightHip, .leftElbow, .rightElbow,
            .leftWrist, .rightWrist, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle
        ]
        return Dictionary(uniqueKeysWithValues: joints.indices.map { index in
            let a = first[index]
            let b = finish[index]
            return (joints[index], CGPoint(
                x: a.x + (b.x - a.x) * position,
                y: a.y + (b.y - a.y) * position
            ))
        })
    }
}
