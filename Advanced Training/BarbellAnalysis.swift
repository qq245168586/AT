import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import Vision

/// All boxes and centers use normalized, top-left-oriented video coordinates.
struct BarbellSample: Codable, Identifiable, Hashable {
    let time: Double
    let box: CGRect
    let confidence: Float

    var id: Double { time }
    var center: CGPoint { CGPoint(x: box.midX, y: box.midY) }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.time == rhs.time && lhs.box == rhs.box && lhs.confidence == rhs.confidence
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(time)
        hasher.combine(box.origin.x)
        hasher.combine(box.origin.y)
        hasher.combine(box.width)
        hasher.combine(box.height)
        hasher.combine(confidence)
    }
}

struct BarbellAnalysis: Codable, Hashable {
    let size: CGSize
    let duration: Double
    let samples: [BarbellSample]
    let stoppedEarly: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.size == rhs.size && lhs.duration == rhs.duration &&
            lhs.samples == rhs.samples && lhs.stoppedEarly == rhs.stoppedEarly
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(size.width)
        hasher.combine(size.height)
        hasher.combine(duration)
        hasher.combine(samples)
        hasher.combine(stoppedEarly)
    }

    /// Signed vertical velocity and planar speed, in source video pixels per second.
    struct Velocity: Identifiable {
        let time: Double
        let vertical: Double
        let planar: Double
        var id: Double { time }
    }

    func velocities() -> [Velocity] {
        guard samples.count > 1 else { return [] }
        var start = 0
        var end = 0
        let window = 0.065

        return samples.indices.compactMap { index in
            let time = samples[index].time
            while start < index, samples[start + 1].time <= time - window {
                start += 1
            }
            end = max(end, index)
            while end + 1 < samples.count, samples[end].time < time + window {
                end += 1
            }

            let a = samples[start]
            let b = samples[end]
            let elapsed = b.time - a.time
            guard elapsed > 0 else { return nil }
            let horizontal = (b.center.x - a.center.x) * size.width / elapsed
            let vertical = (a.center.y - b.center.y) * size.height / elapsed
            return Velocity(time: time, vertical: vertical, planar: hypot(horizontal, vertical))
        }
    }

    func nearestSample(at seconds: Double) -> BarbellSample? {
        guard let first = samples.first, let last = samples.last,
              seconds >= first.time - 0.04, seconds <= last.time + 0.04 else { return nil }
        guard let sample = samples.min(by: { abs($0.time - seconds) < abs($1.time - seconds) }),
              abs(sample.time - seconds) <= 0.125 else { return nil }
        return sample
    }

    func metersPerPixel(diameterCM: Double?) -> Double? {
        guard let diameterCM, diameterCM.isFinite, diameterCM > 0,
              let seed = samples.first, seed.box.height > 0, size.height > 0 else { return nil }
        return diameterCM / 100 / (seed.box.height * size.height)
    }
}

struct BarbellVideoFrame {
    let image: CGImage
    let time: Double
    let duration: Double
}

enum BarbellTrackingError: LocalizedError {
    case invalidVideo
    case invalidTarget
    case decodingFailed
    case noMovementSamples

    var errorDescription: String? {
        switch self {
        case .invalidVideo: AppStrings.Tracking.invalidVideo
        case .invalidTarget: AppStrings.Tracking.invalidTarget
        case .decodingFailed: AppStrings.Tracking.decodingFailed
        case .noMovementSamples: AppStrings.Tracking.noMovementSamples
        }
    }
}

enum BarbellTracker {
    static let maximumDuration = 60.0

    nonisolated static func preview(_ url: URL, at seconds: Double = 0) async throws -> BarbellVideoFrame {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0, duration <= maximumDuration + 0.15,
              try await !asset.loadTracks(withMediaType: .video).isEmpty else {
            throw BarbellTrackingError.invalidVideo
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1080, height: 1080)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 15)
        let requestTime = CMTime(seconds: min(max(0, seconds), max(0, duration - 0.05)), preferredTimescale: 600)
        let frame = try await generator.image(at: requestTime)
        return BarbellVideoFrame(image: frame.image, time: frame.actualTime.seconds, duration: duration)
    }

    /// Suggest round contours for a side-on plate. Users confirm or replace the candidate.
    nonisolated static func plateCandidate(in image: CGImage) -> CGRect? {
        if let rim = BarbellPlateDetector.candidate(in: image) {
            return rim
        }
        let aspectRatio = Double(image.width) / Double(image.height)
        var best: (box: CGRect, score: Double)?

        for darkOnLight in [true, false] {
            let request = VNDetectContoursRequest()
            request.maximumImageDimension = 640
            request.contrastAdjustment = 1.4
            request.detectsDarkOnLight = darkOnLight
            guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil,
                  let observation = request.results?.first else { continue }

            for index in 0..<observation.contourCount {
                guard let contour = try? observation.contour(at: index) else { continue }
                let box = contour.normalizedPath.boundingBox
                let width = box.width * aspectRatio
                let height = box.height
                guard width > 0.035, height > 0.035,
                      width < 0.65 * aspectRatio, height < 0.65,
                      abs(log(width / height)) < 0.4,
                      contour.pointCount >= 8 else { continue }

                // A plate has a nearly circular silhouette rather than a rectangular outline.
                let points = contour.normalizedPoints.map {
                    CGPoint(x: Double($0.x) * aspectRatio, y: Double($0.y))
                }
                var area = 0.0
                var perimeter = 0.0
                for i in points.indices {
                    let a = points[i]
                    let b = points[(i + 1) % points.count]
                    area += a.x * b.y - b.x * a.y
                    perimeter += hypot(b.x - a.x, b.y - a.y)
                }
                guard perimeter > 0 else { continue }
                let circularity = 2 * .pi * abs(area) / (perimeter * perimeter)
                guard circularity > 0.80 else { continue }
                let score = circularity * min(width, height) * exp(-abs(log(width / height)))
                if score > (best?.score ?? 0) {
                    best = (topLeft(box), score)
                }
            }
        }
        return best?.box
    }

    nonisolated static func track(
        url: URL,
        seedTime: Double,
        seedBox: CGRect,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> BarbellAnalysis {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0, duration <= maximumDuration + 0.15,
              seedTime.isFinite, seedTime >= 0, seedTime < duration,
              let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw BarbellTrackingError.invalidVideo
        }

        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        guard seedBox.width >= 0.015, seedBox.height >= 0.015, unit.contains(seedBox) else {
            throw BarbellTrackingError.invalidTarget
        }

        let naturalSize = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let displayed = CGRect(origin: .zero, size: naturalSize).applying(transform).standardized.size
        guard displayed.width > 0, displayed.height > 0 else { throw BarbellTrackingError.invalidVideo }

        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(
            start: CMTime(seconds: seedTime, preferredTimescale: 600),
            end: CMTime(seconds: duration, preferredTimescale: 600)
        )
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw BarbellTrackingError.decodingFailed }
        reader.add(output)
        guard reader.startReading() else { throw BarbellTrackingError.decodingFailed }
        defer { if reader.status == .reading { reader.cancelReading() } }

        let orientation = imageOrientation(transform)
        let tracker = LiveBarbellTracker(maximumFrameRate: 60)

        var samples: [BarbellSample] = []
        var lastTime = -Double.infinity
        var lastProgress = 0.0
        var stoppedEarly = false

        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            guard time.isFinite, time >= seedTime - 0.02,
                  time - lastTime >= 1.0 / 60.0 - 0.001,
                  let pixels = CMSampleBufferGetImageBuffer(sample) else { continue }

            let update: LiveBarbellDetection?
            if samples.isEmpty {
                update = autoreleasepool {
                    tracker.seed(seedBox, pixels: pixels, time: time, orientation: orientation)
                }
            } else {
                update = autoreleasepool {
                    tracker.process(pixels, at: time, orientation: orientation)
                }
            }
            if let update, update.isLocked, let box = update.box {
                if !samples.isEmpty && time - lastTime > 0.25 {
                    stoppedEarly = true
                    break
                }
                samples.append(BarbellSample(time: time, box: box, confidence: update.confidence))
                lastTime = time
            } else if time - lastTime > 0.25 {
                stoppedEarly = true
                break
            }
            let fraction = min(1, max(0, (time - seedTime) / (duration - seedTime)))
            if fraction - lastProgress >= 0.025 {
                progress(fraction)
                lastProgress = fraction
            }
        }

        if let last = samples.last, duration - last.time > 0.25 { stoppedEarly = true }
        if reader.status == .failed { throw reader.error ?? BarbellTrackingError.decodingFailed }
        guard samples.count >= 2 else { throw BarbellTrackingError.noMovementSamples }
        progress(1)
        return BarbellAnalysis(size: displayed, duration: duration, samples: samples, stoppedEarly: stoppedEarly)
    }

    private static func topLeft(_ box: CGRect) -> CGRect {
        CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
    }

    private static func imageOrientation(_ transform: CGAffineTransform) -> CGImagePropertyOrientation {
        let a = Int(transform.a.rounded())
        let b = Int(transform.b.rounded())
        let c = Int(transform.c.rounded())
        let d = Int(transform.d.rounded())

        switch (a, b, c, d) {
        case (0, 1, -1, 0): return .right
        case (0, -1, 1, 0): return .left
        case (-1, 0, 0, -1): return .down
        case (-1, 0, 0, 1): return .upMirrored
        case (1, 0, 0, -1): return .downMirrored
        case (0, 1, 1, 0): return .leftMirrored
        case (0, -1, -1, 0): return .rightMirrored
        default: return .up
        }
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
