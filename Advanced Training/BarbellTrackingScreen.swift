import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

struct BarbellTrackingTab: View {
    private enum Destination: Hashable {
        case new(URL, BarbellCaptureSeed?)
        case saved(BarbellRecord)
    }

    @State private var path: [Destination] = []
    @State private var records = BarbellRecords.load()
    @State private var selectedVideo: PhotosPickerItem?
    @State private var capturing = false
    @State private var importing = false
    @State private var error: String?

    var body: some View {
        NavigationStack(path: $path) {
            DemoPage {
                VStack(alignment: .leading, spacing: 12) {
                    Label(AppStrings.Tracking.capture, systemImage: AppSymbol.scope)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DemoTheme.accent)
                    Text(AppStrings.Tracking.heading)
                        .font(.title.weight(.heavy))
                    Text(AppStrings.Tracking.guide)
                        .font(.subheadline)
                        .foregroundStyle(DemoTheme.muted)
                }
                .padding(.vertical, 8)

                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    PrimaryAction(title: AppStrings.Tracking.record, symbol: AppSymbol.videoFill) {
                        capturing = true
                    }
                }
                PhotosPicker(
                    selection: $selectedVideo,
                    matching: .videos,
                    preferredItemEncoding: .current
                ) {
                    Panel {
                        DemoRow(
                            title: AppStrings.Tracking.importVideo,
                            value: importing ? AppStrings.Tracking.importing : nil,
                            symbol: AppSymbol.photoOnRectangle, chevron: true
                        )
                    }
                }
                .buttonStyle(.plain)
                .disabled(importing)
                Text(AppStrings.Tracking.limits)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)

                if let error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(DemoTheme.warning)
                }

                SectionTitle(AppStrings.Tracking.history)
                if records.isEmpty {
                    Panel {
                        Text(AppStrings.Tracking.emptyHistory)
                            .font(.subheadline)
                            .foregroundStyle(DemoTheme.muted)
                            .padding(16)
                    }
                } else {
                    Panel {
                        ForEach(records) { record in
                            if record.id != records.first?.id {
                                Divider().padding(.horizontal, 14)
                            }
                            NavigationLink(value: Destination.saved(record)) {
                                DemoRow(
                                    title: record.createdAt.formatted(date: .abbreviated, time: .shortened),
                                    value: AppStrings.Tracking.duration(record.analysis.duration),
                                    symbol: AppSymbol.lineChart, chevron: true
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle(AppStrings.Tracking.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case let .new(url, capture):
                    BarbellSessionScreen(url: url, capture: capture, onSaved: refresh)
                case let .saved(record):
                    BarbellSessionScreen(url: record.videoURL, record: record, onSaved: refresh)
                }
            }
            .fullScreenCover(isPresented: $capturing) {
                BarbellLiveCaptureScreen { url, capture in
                    error = nil
                    path.append(.new(url, capture))
                }
            }
            .task(id: selectedVideo) {
                guard let selectedVideo else { return }
                importing = true
                error = nil
                var temporaryURL: URL?
                defer {
                    if let temporaryURL { try? FileManager.default.removeItem(at: temporaryURL) }
                    importing = false
                    self.selectedVideo = nil
                }
                do {
                    guard let movie = try await selectedVideo.loadTransferable(type: ImportedMovie.self) else {
                        throw BarbellTrackingError.invalidVideo
                    }
                    temporaryURL = movie.url
                    try Task.checkCancellation()
                    let duration = try await AVURLAsset(url: movie.url).load(.duration).seconds
                    guard duration.isFinite, duration > 0,
                          duration <= BarbellTracker.maximumDuration + 0.15 else {
                        throw BarbellTrackingError.invalidVideo
                    }
                    try Task.checkCancellation()
                    path.append(.new(movie.url, nil))
                    temporaryURL = nil
                } catch is CancellationError {
                    return
                } catch {
                    self.error = error.localizedDescription
                }
            }
            .onChange(of: path) { oldPath, newPath in
                for destination in oldPath where !newPath.contains(destination) {
                    if case let .new(url, _) = destination { try? FileManager.default.removeItem(at: url) }
                }
            }
            .onAppear(perform: refresh)
        }
    }

    private func refresh() {
        records = BarbellRecords.load()
    }
}

private struct BarbellSessionScreen: View {
    let url: URL
    let onSaved: () -> Void
    let settings: BarbellCaptureSettings?

    @State private var pendingSeed: CGRect?
    @State private var frame: BarbellVideoFrame?
    @State private var requestedTime = 0.0
    @State private var frameRequestID = UUID()
    @State private var seedTime = 0.0
    @State private var selection: CGRect?
    @State private var suggested = false
    @State private var analysis: BarbellAnalysis?
    @State private var savedRecord: BarbellRecord?
    @State private var diameterText = ""
    @FocusState private var diameterFocused: Bool
    @State private var calibrated = false
    @State private var loading = true
    @State private var analyzing = false
    @State private var analysisProgress = 0.0
    @State private var trackingID: UUID?
    @State private var saving = false
    @State private var error: String?

    init(url: URL, record: BarbellRecord? = nil, capture: BarbellCaptureSeed? = nil, onSaved: @escaping () -> Void) {
        self.url = url
        self.onSaved = onSaved
        self.settings = capture?.settings ?? record?.settings
        _pendingSeed = State(initialValue: capture?.box)
        _savedRecord = State(initialValue: record)
        _analysis = State(initialValue: record?.analysis)
        let diameter = capture?.settings.plateDiameterCM ?? record?.diameterCM
        _calibrated = State(initialValue: diameter != nil)
        _diameterText = State(initialValue: diameter.map(AppStrings.NumberInput.text) ?? "")
        _loading = State(initialValue: record == nil)
    }

    private var diameter: Double? {
        guard calibrated,
              let number = AppStrings.NumberInput.parse(diameterText),
              number.isFinite, number > 0, number <= 300 else { return nil }
        return number
    }

    var body: some View {
        Group {
            if let analysis {
                DemoPage {
                    BarbellResultView(url: url, analysis: analysis, diameterCM: diameter, settings: settings)
                    calibration
                    let saveTitle = savedRecord == nil ? AppStrings.Tracking.save : AppStrings.Tracking.update
                    PrimaryAction(
                        title: saving ? AppStrings.Tracking.saving : saveTitle,
                        symbol: AppSymbol.trayAndArrowDown
                    ) {
                        save(analysis)
                    }
                    .disabled(saving || (calibrated && diameter == nil))
                    Button(AppStrings.Tracking.reselect, systemImage: AppSymbol.scope) {
                        resetAnalysis()
                    }
                    .font(.subheadline.weight(.medium))
                    .disabled(saving)
                    if let savedRecord {
                        Label(AppStrings.Tracking.saved(at: savedRecord.createdAt),
                              systemImage: AppSymbol.checkmarkCircle)
                            .font(.caption)
                            .foregroundStyle(DemoTheme.muted)
                    }
                    errorLabel
                }
            } else {
                DemoPage {
                    if loading {
                        ProgressView(AppStrings.Video.loading)
                            .frame(maxWidth: .infinity, minHeight: 180)
                    } else if let frame {
                        targetPicker(frame)
                        calibration

                        if analyzing {
                            VStack(alignment: .leading, spacing: 10) {
                                ProgressView(value: analysisProgress)
                                Text(AppStrings.Tracking.progress(analysisProgress))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(DemoTheme.muted)
                                Button(AppStrings.Tracking.cancel) {
                                    trackingID = nil
                                    analyzing = false
                                }
                            }
                        } else {
                            PrimaryAction(title: AppStrings.Tracking.start, symbol: AppSymbol.scope) {
                                diameterFocused = false
                                error = nil
                                analysisProgress = 0
                                analyzing = true
                                trackingID = UUID()
                            }
                            .disabled(selection == nil || (calibrated && diameter == nil))
                        }
                    }
                    errorLabel
                }
            }
        }
        .navigationTitle(analysis == nil ? AppStrings.Tracking.selectTarget : AppStrings.Tracking.analysis)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(saving)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(AppStrings.Common.done) { diameterFocused = false }
            }
        }
        .task(id: frameRequestID) {
            guard analysis == nil else { return }
            await loadFrame()
        }
        .task(id: trackingID) {
            guard let run = trackingID, let selection, let frame else { return }
            await runAnalysis(id: run, seedTime: frame.time, box: selection)
        }
    }

    @ViewBuilder
    private var errorLabel: some View {
        if let error {
            Label(error, systemImage: AppSymbol.exclamationmarkTriangle)
                .font(.footnote)
                .foregroundStyle(DemoTheme.warning)
        }
    }

    private func targetPicker(_ frame: BarbellVideoFrame) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TargetSelectionView(image: frame.image, selection: $selection) {
                suggested = false
            }
            .frame(height: 310)
            .allowsHitTesting(!analyzing)
            .accessibilityLabel(AppStrings.Tracking.selection)

            if suggested {
                Label(AppStrings.Tracking.automaticSelection, systemImage: AppSymbol.scope)
                    .font(.footnote)
                    .foregroundStyle(DemoTheme.accent)
            } else {
                Text(selection == nil ? AppStrings.Tracking.selectGuide
                     : AppStrings.Tracking.reselectGuide)
                    .font(.footnote)
                    .foregroundStyle(DemoTheme.muted)
            }

            HStack {
                Text(AppStrings.Tracking.firstFrame)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(AppStrings.Tracking.frameTime(seedTime))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(DemoTheme.muted)
            }
            Slider(value: $seedTime, in: 0...max(0.05, frame.duration - 0.05)) { editing in
                if !editing, abs(seedTime - requestedTime) > 0.001 {
                    requestedTime = seedTime
                    frameRequestID = UUID()
                }
            }
            .accessibilityLabel(AppStrings.Tracking.chooseFrame)
            .disabled(analyzing)
        }
    }

    private var calibration: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(AppStrings.Tracking.calibrate, isOn: $calibrated)
                .font(.subheadline.weight(.medium))

            if calibrated {
                HStack(spacing: 10) {
                    Text(AppStrings.Tracking.targetHeight)
                        .font(.subheadline)
                    Spacer()
                    TextField(AppStrings.Tracking.diameterPlaceholder, text: $diameterText)
                        .keyboardType(.decimalPad)
                        .focused($diameterFocused)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 70)
                    Text(AppStrings.Tracking.centimeters)
                        .font(.subheadline)
                        .foregroundStyle(DemoTheme.muted)
                }
                .padding(12)
                .background(DemoTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                Text(AppStrings.Tracking.calibrationGuide)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)
                if diameter == nil && !diameterText.isEmpty {
                    Text(AppStrings.Tracking.invalidHeight)
                        .font(.caption)
                        .foregroundStyle(DemoTheme.warning)
                }
            }
        }
        .disabled(analyzing || saving)
    }

    private func loadFrame() async {
        loading = true
        selection = nil
        suggested = false
        error = nil
        do {
            let newFrame = try await BarbellTracker.preview(url, at: requestedTime)
            try Task.checkCancellation()
            frame = newFrame
            seedTime = newFrame.time
            loading = false
            if let pendingSeed {
                selection = pendingSeed
                self.pendingSeed = nil
                analysisProgress = 0
                analyzing = true
                trackingID = UUID()
                return
            }
            let candidate = await Task.detached(priority: .userInitiated) {
                BarbellTracker.plateCandidate(in: newFrame.image)
            }.value
            try Task.checkCancellation()
            if selection == nil, let candidate {
                selection = candidate
                suggested = true
            }
        } catch is CancellationError {
            return
        } catch {
            loading = false
            self.error = error.localizedDescription
        }
    }

    private func runAnalysis(id: UUID, seedTime: Double, box: CGRect) async {
        do {
            let result = try await BarbellTracker.track(url: url, seedTime: seedTime, seedBox: box) { fraction in
                Task { @MainActor in
                    if trackingID == id { analysisProgress = fraction }
                }
            }
            try Task.checkCancellation()
            guard trackingID == id else { return }
            analysis = result
        } catch is CancellationError {
            return
        } catch {
            guard trackingID == id else { return }
            self.error = error.localizedDescription
        }
        if trackingID == id {
            analyzing = false
            trackingID = nil
        }
    }

    private func resetAnalysis() {
        let initialTime = analysis?.samples.first?.time ?? 0
        analysis = nil
        trackingID = nil
        requestedTime = initialTime
        frameRequestID = UUID()
    }

    private func save(_ result: BarbellAnalysis) {
        guard !saving else { return }
        saving = true
        error = nil
        let previous = savedRecord
        let scale = diameter
        Task {
            do {
                let record = try await Task.detached(priority: .userInitiated) {
                    try BarbellRecords.save(url: url, analysis: result, diameterCM: scale, settings: settings, previous: previous)
                }.value
                savedRecord = record
                onSaved()
            } catch {
                self.error = AppStrings.Tracking.saveFailed
            }
            saving = false
        }
    }
}

private struct TargetSelectionView: View {
    let image: CGImage
    @Binding var selection: CGRect?
    let onDrag: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let rect = fittedRect(
                aspect: CGFloat(image.width) / CGFloat(image.height), in: proxy.size
            )
            ZStack(alignment: .topLeading) {
                Color.black
                Image(decorative: image, scale: 1)
                    .resizable()
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)

                if let selection {
                    let chosen = screenRect(selection, within: rect)
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(DemoTheme.accent, lineWidth: 2)
                        .frame(width: chosen.width, height: chosen.height)
                        .position(x: chosen.midX, y: chosen.midY)
                    Circle().fill(.white).frame(width: 7, height: 7)
                        .position(x: chosen.midX, y: chosen.midY)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard rect.contains(gesture.startLocation), rect.width > 0, rect.height > 0 else { return }
                        onDrag()
                        let a = normalized(gesture.startLocation, within: rect)
                        let b = normalized(gesture.location, within: rect)
                        let width = abs(b.x - a.x)
                        let height = abs(b.y - a.y)
                        if width < 0.02 || height < 0.02 {
                            let side = 0.13 * min(rect.width, rect.height)
                            let w = side / rect.width
                            let h = side / rect.height
                            selection = CGRect(x: min(1 - w, max(0, a.x - w / 2)),
                                               y: min(1 - h, max(0, a.y - h / 2)),
                                               width: w, height: h)
                        } else {
                            selection = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: width, height: height)
                        }
                    }
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func normalized(_ point: CGPoint, within rect: CGRect) -> CGPoint {
        CGPoint(
            x: min(1, max(0, (point.x - rect.minX) / rect.width)),
            y: min(1, max(0, (point.y - rect.minY) / rect.height))
        )
    }
}

func fittedRect(aspect: CGFloat, in size: CGSize) -> CGRect {
    guard aspect.isFinite, aspect > 0 else { return .zero }
    let width = min(size.width, size.height * aspect)
    let height = width / aspect
    return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                  width: width, height: height)
}

func screenRect(_ normalized: CGRect, within video: CGRect) -> CGRect {
    CGRect(
        x: video.minX + normalized.minX * video.width,
        y: video.minY + normalized.minY * video.height,
        width: normalized.width * video.width,
        height: normalized.height * video.height
    )
}
