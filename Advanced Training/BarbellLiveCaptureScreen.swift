import SwiftUI
import UIKit

enum BarbellVisuals {
    static let lockedGreen = Color(red: 0.25, green: 1, blue: 0.48)
}

struct BarbellCaptureHUD: View {
    let settings: BarbellCaptureSettings?
    let completed: Int
    let meanVelocity: Double?
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if let weight = settings?.weightKG {
                    Text(AppStrings.Capture.weightKG(weight))
                    Circle().fill(.white.opacity(0.45)).frame(width: 3, height: 3)
                }
                Text(settings.map {
                    AppStrings.Capture.progress(completed, target: $0.targetReps)
                } ?? AppStrings.Common.reps(completed))
            }
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white.opacity(0.9))

            Text(AppStrings.Velocity.format(meanVelocity, unit: unit))
                .font(.system(size: 27, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(BarbellVisuals.lockedGreen)
                .contentTransition(.numericText())
            Text(AppStrings.Capture.lastMeanVelocity(unit))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(10)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 9))
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct BarbellLiveCaptureScreen: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = SetVideoCamera(
        detectPose: false, detectBarbell: true, maximumDuration: BarbellTracker.maximumDuration
    )
    @State private var settings = BarbellCaptureSettings()
    @State private var showingSettings = false
    @State private var seed: BarbellCaptureSeed?
    @State private var recordingStart: Date?
    @State private var samples: [BarbellSample] = []
    @State private var repCounter = BarbellRepCounter()
    let onRecord: (URL, BarbellCaptureSeed) -> Void

    private var recording: Bool { camera.status == .recording }
    private var finishing: Bool { camera.status == .finishing }
    private var locked: Bool { camera.barbellDetection.isLocked }
    private var canRecord: Bool { camera.status == .ready && locked }
    private var canClose: Bool { !recording && !finishing }

    var body: some View {
        VStack(spacing: 12) {
            topBar
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            controls
        }
        .padding(.vertical, 10)
        .background(DemoTheme.canvas.ignoresSafeArea())
        .interactiveDismissDisabled(!canClose)
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: camera.barbellDetection) { old, update in
            if !old.isLocked, update.isLocked, camera.status == .ready {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            guard recording, update.isLocked, let box = update.box, let seed else { return }
            let sample = BarbellSample(time: update.time, box: box, confidence: update.confidence)
            samples.append(sample)
            repCounter.append(sample, plateHeight: seed.box.height, videoHeight: update.frameSize.height)
        }
        .onChange(of: camera.finishedClip) { _, url in
            guard let url, let seed else { return }
            onRecord(url, seed)
            dismiss()
        }
        .sheet(isPresented: $showingSettings) {
            BarbellCaptureSettingsScreen(settings: $settings)
                .presentationDetents([.medium])
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: AppSymbol.close)
                    .font(.headline)
                    .frame(width: 38, height: 38)
            }
            .accessibilityLabel(AppStrings.Capture.close)
            .disabled(!canClose)

            Spacer()
            Text(AppStrings.Tracking.capture)
                .font(.headline.weight(.bold))
            Spacer()
            Button {
                showingSettings = true
            } label: {
                Image(systemName: AppSymbol.sliders)
                    .font(.headline)
                    .frame(width: 38, height: 38)
            }
            .accessibilityLabel(AppStrings.Capture.settings)
            .disabled(!canClose)
        }
        .padding(.horizontal, 16)
        .foregroundStyle(.white)
    }

    private var preview: some View {
        GeometryReader { proxy in
            let update = camera.barbellDetection
            let rect = fittedRect(
                aspect: update.frameSize.width / max(1, update.frameSize.height), in: proxy.size
            )
            ZStack(alignment: .topLeading) {
                Color.black
                TrainingCameraPreview(session: camera.session)

                if locked {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(BarbellVisuals.lockedGreen.opacity(0.5), lineWidth: 12)
                        .blur(radius: 13)
                        .frame(width: rect.width, height: rect.height)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .position(x: rect.midX, y: rect.midY)
                        .allowsHitTesting(false)
                }

                if recording && !samples.isEmpty {
                    BarbellTrailOverlay(samples: samples, videoRect: rect,
                                       seconds: samples.last?.time ?? 0,
                                       activeStart: repCounter.repetitions.last?.startTime)
                }

                if let box = update.box {
                    let target = screenRect(box, within: rect)
                    ZStack {
                        if locked {
                            Ellipse()
                                .stroke(BarbellVisuals.lockedGreen.opacity(0.64), lineWidth: 15)
                                .blur(radius: 9)
                            Ellipse()
                                .fill(BarbellVisuals.lockedGreen.opacity(0.09))
                        }
                        Ellipse()
                            .strokeBorder(
                                locked ? BarbellVisuals.lockedGreen : .white.opacity(0.76),
                                style: StrokeStyle(lineWidth: 2, dash: locked ? [] : [5, 5])
                            )
                        Circle()
                            .fill(locked ? BarbellVisuals.lockedGreen : .white.opacity(0.8))
                            .frame(width: 6, height: 6)
                    }
                    .frame(width: target.width, height: target.height)
                    .position(x: target.midX, y: target.midY)
                    .allowsHitTesting(false)
                }

                if recording {
                    BarbellCaptureHUD(
                        settings: settings,
                        completed: repCounter.repetitions.count,
                        meanVelocity: latestVelocity,
                        unit: AppStrings.Velocity.metersPerSecond
                    )
                    .padding(10)
                    .position(x: rect.midX - rect.width * 0.25, y: rect.minY + 46)
                    .allowsHitTesting(false)
                }

                if case let .unavailable(message) = camera.status {
                    Text(message)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .padding(28)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    guard canClose, rect.contains(value.location), rect.width > 0, rect.height > 0 else { return }
                    camera.refocusBarbell(near: CGPoint(
                        x: (value.location.x - rect.minX) / rect.width,
                        y: (value.location.y - rect.minY) / rect.height
                    ))
                }
            )
        }
        .clipped()
    }

    private var latestVelocity: Double? {
        guard let latest = repCounter.repetitions.last, let seed else { return nil }
        let videoHeight = camera.barbellDetection.frameSize.height
        guard videoHeight > 0, seed.box.height > 0 else { return nil }
        return latest.meanVelocityPixels * settings.plateDiameterCM / 100 / (seed.box.height * videoHeight)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: statusIcon)
                Text(statusText).fontWeight(.semibold)
            }
            .font(.subheadline)
            .foregroundStyle(locked ? BarbellVisuals.lockedGreen : DemoTheme.muted)
            .accessibilityIdentifier(AppIdentifier.detectionStatus)

            Text(recording || finishing ? AppStrings.Capture.keepVisible : AppStrings.Capture.guide)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

            if recording, let recordingStart {
                TimelineView(.periodic(from: recordingStart, by: 1)) { context in
                    let elapsed = max(0, Int(context.date.timeIntervalSince(recordingStart)))
                    Label(AppStrings.Capture.elapsed(elapsed), systemImage: AppSymbol.recordCircle)
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(DemoTheme.accent)
                }
            } else {
                Button {
                    showingSettings = true
                } label: {
                    HStack(spacing: 12) {
                        Text(settings.weightKG.map(AppStrings.Capture.weightKG) ?? AppStrings.Capture.weight)
                        Text(AppStrings.Common.reps(settings.targetReps))
                        Text(AppStrings.Capture.diameterCM(settings.plateDiameterCM))
                    }
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .foregroundStyle(DemoTheme.muted)
                }
                .disabled(finishing)
                .accessibilityLabel(AppStrings.Capture.editSettings)
            }

            Button {
                if recording {
                    camera.toggleRecording()
                } else if canRecord, let box = camera.barbellDetection.box {
                    seed = BarbellCaptureSeed(box: box, settings: settings)
                    samples.removeAll()
                    repCounter = BarbellRepCounter()
                    recordingStart = Date()
                    camera.toggleRecording()
                }
            } label: {
                ZStack {
                    Circle().strokeBorder(.white.opacity(canRecord || recording ? 0.95 : 0.28), lineWidth: 3)
                        .frame(width: 72, height: 72)
                    if finishing {
                        ProgressView().tint(.white)
                    } else if recording {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(DemoTheme.action)
                            .frame(width: 31, height: 31)
                    } else {
                        Circle()
                            .fill(canRecord ? DemoTheme.action : Color.gray.opacity(0.35))
                            .frame(width: 58, height: 58)
                    }
                }
            }
            .disabled(!canRecord && !recording)
            .accessibilityLabel(recording ? AppStrings.Camera.stop : AppStrings.Camera.start)
            Text(recording ? AppStrings.Camera.stop : finishing ? AppStrings.Capture.saving : AppStrings.Camera.start)
                .font(.caption.weight(.semibold))
                .foregroundStyle(canRecord || recording ? .white : DemoTheme.muted)
        }
        .padding(.bottom, 6)
    }

    private var statusIcon: String {
        if locked { return AppSymbol.checkmarkCircleFill }
        if camera.barbellDetection.phase == .lost { return AppSymbol.exclamationmarkCircle }
        return AppSymbol.scope
    }

    private var statusText: String {
        if finishing { return AppStrings.Capture.savingVideo }
        if recording {
            return locked ? AppStrings.Capture.recordingLocked : AppStrings.Capture.recovering
        }
        switch camera.status {
        case .loading: return AppStrings.Capture.starting
        case .unavailable: return AppStrings.Capture.unavailable
        default:
            switch camera.barbellDetection.phase {
            case .locked: return AppStrings.Capture.locked
            case .checking: return AppStrings.Capture.checking
            case .lost: return AppStrings.Capture.lost
            case .searching: return AppStrings.Capture.searching
            }
        }
    }
}

private struct BarbellCaptureSettingsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var settings: BarbellCaptureSettings
    @State private var weight = ""
    @State private var diameter = ""
    @State private var repetitions = 5

    private var actualDiameter: Double? {
        let value = AppStrings.NumberInput.parse(diameter)
        return value.flatMap { (5...100).contains($0) ? $0 : nil }
    }

    private var actualWeight: Double? {
        let value = AppStrings.NumberInput.parse(weight)
        return value.flatMap { (0...1000).contains($0) ? $0 : nil }
    }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    Text(AppStrings.Capture.weightLabel)
                    Spacer()
                    TextField(AppStrings.Common.optional, text: $weight).keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                Stepper(AppStrings.Capture.targetReps(repetitions), value: $repetitions, in: 1...30)
                HStack {
                    Text(AppStrings.Capture.diameterLabel)
                    Spacer()
                    TextField(AppStrings.Tracking.diameterPlaceholder, text: $diameter).keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                Text(AppStrings.Capture.diameterGuide)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)
            }
            .navigationTitle(AppStrings.Capture.settings)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.Common.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.Common.done) {
                        guard let actualDiameter else { return }
                        settings = BarbellCaptureSettings(weightKG: actualWeight,
                                                          targetReps: repetitions,
                                                          plateDiameterCM: actualDiameter)
                        dismiss()
                    }
                    .disabled(actualDiameter == nil || (!weight.isEmpty && actualWeight == nil))
                }
            }
            .onAppear {
                weight = settings.weightKG.map(AppStrings.NumberInput.text) ?? ""
                diameter = AppStrings.NumberInput.text(settings.plateDiameterCM)
                repetitions = settings.targetReps
            }
        }
    }
}

/// Shared live and review trail, with gaps where the target was not observed.
struct BarbellTrailOverlay: View {
    let samples: [BarbellSample]
    let videoRect: CGRect
    let seconds: Double
    var activeStart: Double? = nil

    var body: some View {
        Canvas { context, _ in
            let visible = samples.filter { $0.time <= seconds }
            func trace(_ points: [BarbellSample]) -> Path {
                var path = Path()
                var previous: BarbellSample?
                for sample in points {
                    let point = CGPoint(
                        x: videoRect.minX + sample.center.x * videoRect.width,
                        y: videoRect.minY + sample.center.y * videoRect.height
                    )
                    if let previous, sample.time - previous.time <= 0.25 {
                        path.addLine(to: point)
                    } else {
                        path.move(to: point)
                    }
                    previous = sample
                }
                return path
            }
            let previous = trace(visible.filter { $0.time < (activeStart ?? -.infinity) })
            context.stroke(previous, with: .color(.white.opacity(0.53)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            let current = trace(visible.filter { $0.time >= (activeStart ?? -.infinity) })
            context.stroke(current, with: .color(.black.opacity(0.65)),
                           style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            context.stroke(current, with: .color(BarbellVisuals.lockedGreen),
                           style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
