import AVFoundation
import Charts
import SwiftUI

struct BarbellResultView: View {
    let url: URL
    let analysis: BarbellAnalysis
    let diameterCM: Double?
    let settings: BarbellCaptureSettings?
    private let repetitions: [BarbellRepetition]
    private let velocities: [BarbellAnalysis.Velocity]

    @State private var player = AVPlayer()
    @State private var observer: Any?
    @State private var seconds = 0.0
    @State private var playing = false
    @State private var slow = false
    @State private var dragging = false
    @State private var showPath = true

    init(url: URL, analysis: BarbellAnalysis, diameterCM: Double?, settings: BarbellCaptureSettings? = nil) {
        self.url = url
        self.analysis = analysis
        self.diameterCM = diameterCM
        self.settings = settings
        self.repetitions = analysis.repetitions()
        self.velocities = analysis.velocities()
        _seconds = State(initialValue: analysis.samples.first?.time ?? 0)
    }

    private var scale: Double { analysis.metersPerPixel(diameterCM: diameterCM) ?? 1 }
    private var unit: String {
        analysis.metersPerPixel(diameterCM: diameterCM) == nil
            ? AppStrings.Velocity.pixelsPerSecond
            : AppStrings.Velocity.metersPerSecond
    }
    private var current: BarbellAnalysis.Velocity? {
        guard analysis.nearestSample(at: seconds) != nil else { return nil }
        return velocities.min { abs($0.time - seconds) < abs($1.time - seconds) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            videoReview

            Slider(value: $seconds, in: 0...max(0.1, analysis.duration)) { editing in
                dragging = editing
                if !editing { seek(to: seconds) }
            }
            .accessibilityLabel(AppStrings.Results.progress)

            HStack {
                Button(
                    playing ? AppStrings.Video.pause : AppStrings.Video.play,
                    systemImage: playing ? AppSymbol.pauseFill : AppSymbol.playFill
                ) {
                    if playing {
                        player.pause()
                    } else {
                        if seconds >= analysis.duration - 0.05 {
                            seek(to: analysis.samples.first?.time ?? 0)
                        }
                        player.playImmediately(atRate: slow ? 0.5 : 1)
                    }
                    playing.toggle()
                }
                .buttonStyle(.bordered)
                Button(slow ? AppStrings.Video.halfRate : AppStrings.Video.normalRate) {
                    slow.toggle()
                    if playing { player.rate = slow ? 0.5 : 1 }
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(slow ? AppStrings.Results.restoreSpeed : AppStrings.Results.halfSpeed)
                Spacer()
                Toggle(AppStrings.Results.path, isOn: $showPath)
                    .fixedSize()
                    .font(.caption)
            }

            if analysis.stoppedEarly {
                let last = analysis.samples.last?.time ?? 0
                Label(AppStrings.Results.stoppedEarly(at: last),
                      systemImage: AppSymbol.exclamationmarkTriangle)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.warning)
            }

            HStack(alignment: .top, spacing: 10) {
                metric(AppStrings.Results.currentVertical, value: current?.vertical, color: BarbellVisuals.lockedGreen)
                metric(AppStrings.Results.peakUpward, value: velocities.map(\.vertical).max().map { max(0, $0) })
            }
            speedChart
            HStack {
                Text(AppStrings.Results.planar)
                    .font(.subheadline)
                Spacer()
                Text(AppStrings.Results.measurement(format(current?.planar), unit: unit))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
            }
            .foregroundStyle(DemoTheme.muted)
        }
        .onAppear {
            player.replaceCurrentItem(with: AVPlayerItem(url: url))
            seek(to: seconds)
            if observer == nil {
                observer = player.addPeriodicTimeObserver(
                    forInterval: CMTime(value: 1, timescale: 20), queue: .main
                ) { time in
                    guard !dragging, time.seconds.isFinite else { return }
                    seconds = min(analysis.duration, max(0, time.seconds))
                    if seconds >= analysis.duration - 0.05 && player.rate == 0 { playing = false }
                }
            }
        }
        .onDisappear {
            player.pause()
            playing = false
            if let observer {
                player.removeTimeObserver(observer)
                self.observer = nil
            }
        }
    }

    private var videoReview: some View {
        let completed = repetitions.filter { $0.completedAt <= seconds }
        return GeometryReader { proxy in
            let rect = fittedRect(aspect: analysis.size.width / analysis.size.height, in: proxy.size)
            ZStack(alignment: .topLeading) {
                Color.black
                PlayerSurface(player: player)
                if showPath {
                    BarbellTrailOverlay(samples: analysis.samples, videoRect: rect,
                                        seconds: seconds, activeStart: completed.last?.startTime)
                    if let sample = analysis.nearestSample(at: seconds) {
                        let box = screenRect(sample.box, within: rect)
                        Circle()
                            .fill(BarbellVisuals.lockedGreen)
                            .frame(width: 9, height: 9)
                            .overlay { Circle().strokeBorder(.white, lineWidth: 1) }
                            .position(x: box.midX, y: box.midY)
                    }
                }
                BarbellCaptureHUD(settings: settings, completed: completed.count,
                                 meanVelocity: completed.last.map { $0.meanVelocityPixels * scale },
                                 unit: unit)
                    .padding(8)
                    .frame(width: rect.width, height: rect.height, alignment: .topLeading)
                    .position(x: rect.midX, y: rect.midY)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: analysis.size.height > analysis.size.width ? 440 : 270)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func metric(_ title: String, value: Double?, color: Color = DemoTheme.ink) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
            Text(format(value))
                .font(.system(size: 31, weight: .heavy, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(color)
                .accessibilityLabel(AppStrings.Results.metricLabel(title, value: format(value), unit: unit))
            Text(unit)
                .font(.caption.weight(.medium))
                .foregroundStyle(DemoTheme.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DemoTheme.surface, in: RoundedRectangle(cornerRadius: 14))
    }

    private var speedChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(AppStrings.Results.chartTitle(unit))
            let strideBy = max(1, velocities.count / 450)
            let values = stride(from: 0, to: velocities.count, by: strideBy).map { velocities[$0] }
            Chart {
                RuleMark(y: .value(AppStrings.Results.stationary, 0))
                    .foregroundStyle(DemoTheme.line)
                ForEach(values) { value in
                    LineMark(
                        x: .value(AppStrings.Results.time, value.time),
                        y: .value(AppStrings.Results.speed, value.vertical * scale)
                    )
                    .foregroundStyle(DemoTheme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                }
                RuleMark(x: .value(AppStrings.Results.position, seconds))
                    .foregroundStyle(.white.opacity(0.7))
            }
            .chartXScale(domain: 0...max(0.1, analysis.duration))
            .chartXAxis {
                AxisMarks { axis in
                    AxisGridLine()
                    AxisValueLabel {
                        if let time = axis.as(Double.self) {
                            Text(AppStrings.Results.axisTime(time))
                        }
                    }
                }
            }
            .frame(height: 150)
            Text(AppStrings.Results.direction)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
        }
    }

    private func format(_ value: Double?) -> String {
        AppStrings.Velocity.format(value.map { $0 * scale }, unit: unit)
    }

    private func seek(to time: Double) {
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }
}

