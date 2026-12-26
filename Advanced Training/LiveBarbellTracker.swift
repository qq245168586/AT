import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import ImageIO
import Vision

struct LiveBarbellDetection: Equatable {
    enum Phase {
        case searching, checking, locked, lost
    }

    var phase: Phase = .searching
    var box: CGRect?
    var time = 0.0
    var frameSize = CGSize(width: 720, height: 1280)
    var confidence: Float = 0

    var isLocked: Bool { phase == .locked && box != nil }
}

/// Owned by a serial video-processing queue.
final class LiveBarbellTracker {
    private let imageContext = CIContext(options: [.cacheIntermediates: false])
    private var handler: VNSequenceRequestHandler?
    private var request: VNTrackObjectRequest?
    private var candidate: CGRect?
    private var stableCount = 0
    private var lastProcessed = -Double.infinity
    private var lastSearch = -Double.infinity
    private var lastCorrection = -Double.infinity
    private var preferredPoint: CGPoint?
    private var previous: LiveBarbellDetection?
    private var last: LiveBarbellDetection?
    private var targetSize: CGSize?
    private var targetColor: BarbellPlateDetector.RimColor?
    private var hasManualSeed = false
    private let minimumFrameInterval: Double

    init(maximumFrameRate: Double = 30) {
        minimumFrameInterval = 1 / maximumFrameRate
    }

    func reset(near point: CGPoint? = nil) {
        handler = nil
        request = nil
        candidate = nil
        stableCount = 0
        lastProcessed = -.infinity
        lastSearch = -.infinity
        lastCorrection = -.infinity
        preferredPoint = point
        previous = nil
        last = nil
        targetSize = nil
        targetColor = nil
        hasManualSeed = false
    }

    func seed(
        _ box: CGRect, pixels: CVPixelBuffer, time: Double, orientation: CGImagePropertyOrientation = .up
    ) -> LiveBarbellDetection {
        reset(near: CGPoint(x: box.midX, y: box.midY))
        hasManualSeed = true
        targetSize = box.size
        if let image = detectionImage(pixels, orientation: orientation) {
            targetColor = BarbellPlateDetector.signature(in: image, box: box)
        }
        lastProcessed = time
        lastCorrection = time
        _ = beginOpticalTracking(box, pixels: pixels, orientation: orientation)
        return accept(box, time: time, size: displaySize(pixels, orientation), confidence: 1)
    }

    func process(
        _ pixels: CVPixelBuffer, at time: Double, orientation: CGImagePropertyOrientation = .up
    ) -> LiveBarbellDetection? {
        let size = displaySize(pixels, orientation)
        guard time.isFinite, time - lastProcessed >= minimumFrameInterval - 0.001 else { return nil }
        lastProcessed = time

        if let last, let lastBox = last.box {
            let predicted = predictedCenter(at: time) ?? CGPoint(x: lastBox.midX, y: lastBox.midY)
            var optical = trackOptically(pixels, orientation: orientation)

            if let result = optical,
               !Self.plausible(result.box, near: predicted, expected: targetSize ?? lastBox.size) {
                optical = nil
            }

            // Re-check the rim periodically and whenever optical tracking fails. This is
            // particularly important during fast cleans, when a texture tracker can lose the disc.
            if optical == nil || time - lastCorrection >= 0.13 {
                lastCorrection = time
                let expected = targetSize ?? lastBox.size
                if let image = detectionImage(pixels, orientation: orientation) {
                    if let rim = BarbellPlateDetector.candidate(in: image, near: predicted,
                                                                expected: expected, color: targetColor),
                       Self.plausible(rim, near: predicted, expected: expected) {
                        if let optical {
                            let shift = hypot(rim.midX - optical.box.midX, rim.midY - optical.box.midY)
                            if shift <= max(expected.width, expected.height) * 0.075 {
                                return accept(optical.box, time: time, size: size, confidence: optical.confidence)
                            }
                        }
                        _ = beginOpticalTracking(rim, pixels: pixels, orientation: orientation)
                        return accept(rim, time: time, size: size, confidence: 0.8)
                    }
                    if let result = optical, let targetColor,
                       !BarbellPlateDetector.matchesColor(in: image, box: result.box, color: targetColor) {
                        optical = nil
                    }
                }
            }

            if let optical {
                return accept(optical.box, time: time, size: size, confidence: optical.confidence)
            }

            request = nil
            handler = nil
            // Keep the target's position and size through a brief tracking failure. A
            // longer live-camera loss requires another stable detection before recording.
            if !hasManualSeed && time - last.time > 0.75 {
                reset(near: preferredPoint)
            }
            return LiveBarbellDetection(phase: .lost, time: time, frameSize: size)
        }

        guard time - lastSearch >= 0.20 else { return nil }
        lastSearch = time
        guard let box = detect(pixels, orientation: orientation, near: preferredPoint, expected: nil) else {
            stableCount = 0
            candidate = nil
            return LiveBarbellDetection(phase: .searching, time: time, frameSize: size)
        }

        if let candidate, Self.matches(box, candidate) {
            stableCount += 1
        } else {
            stableCount = 1
        }
        candidate = box
        guard stableCount >= 3,
              beginOpticalTracking(box, pixels: pixels, orientation: orientation) else {
            return LiveBarbellDetection(phase: .checking, box: box, time: time, frameSize: size)
        }
        targetSize = box.size
        if let image = detectionImage(pixels, orientation: orientation) {
            targetColor = BarbellPlateDetector.signature(in: image, box: box)
        }
        lastCorrection = time
        return accept(box, time: time, size: size, confidence: 0.8)
    }

    private func detect(
        _ pixels: CVPixelBuffer, orientation: CGImagePropertyOrientation, near: CGPoint?, expected: CGSize?
    ) -> CGRect? {
        guard let image = detectionImage(pixels, orientation: orientation) else { return nil }
        return BarbellPlateDetector.candidate(in: image, near: near, expected: expected)
    }

    private func detectionImage(_ pixels: CVPixelBuffer, orientation: CGImagePropertyOrientation) -> CGImage? {
        let source = CIImage(cvPixelBuffer: pixels).oriented(orientation)
        let ratio = min(1, 480 / max(source.extent.width, source.extent.height))
        let reduced = source.transformed(by: CGAffineTransform(scaleX: ratio, y: ratio))
        return imageContext.createCGImage(reduced, from: reduced.extent)
    }

    private func beginOpticalTracking(
        _ box: CGRect, pixels: CVPixelBuffer, orientation: CGImagePropertyOrientation
    ) -> Bool {
        self.handler = nil
        self.request = nil
        let handler = VNSequenceRequestHandler()
        let request = VNTrackObjectRequest(detectedObjectObservation: VNDetectedObjectObservation(
            boundingBox: Self.topLeft(box)
        ))
        request.trackingLevel = .accurate
        guard (try? handler.perform([request], on: pixels, orientation: orientation)) != nil,
              let observation = request.results?.first as? VNDetectedObjectObservation,
              observation.confidence >= 0.45 else { return false }

        request.inputObservation = observation
        self.handler = handler
        self.request = request
        return true
    }

    private func trackOptically(
        _ pixels: CVPixelBuffer, orientation: CGImagePropertyOrientation
    ) -> (box: CGRect, confidence: Float)? {
        guard let handler, let request,
              (try? handler.perform([request], on: pixels, orientation: orientation)) != nil,
              let observation = request.results?.first as? VNDetectedObjectObservation,
              observation.confidence >= 0.48 else { return nil }
        request.inputObservation = observation
        return (Self.topLeft(observation.boundingBox), observation.confidence)
    }

    private func accept(_ box: CGRect, time: Double, size: CGSize, confidence: Float) -> LiveBarbellDetection {
        let update = LiveBarbellDetection(phase: .locked, box: box, time: time, frameSize: size, confidence: confidence)
        previous = last
        last = update
        preferredPoint = CGPoint(x: box.midX, y: box.midY)
        return update
    }

    private func predictedCenter(at time: Double) -> CGPoint? {
        guard let last, let box = last.box else { return nil }
        let center = CGPoint(x: box.midX, y: box.midY)
        guard let previous, let prior = previous.box, last.time > previous.time else { return center }
        let factor = min(4, (time - last.time) / (last.time - previous.time))
        let dx = max(-0.14, min(0.14, (center.x - prior.midX) * factor))
        let dy = max(-0.14, min(0.14, (center.y - prior.midY) * factor))
        return CGPoint(x: max(0, min(1, center.x + dx)), y: max(0, min(1, center.y + dy)))
    }

    private func displaySize(_ pixels: CVPixelBuffer, _ orientation: CGImagePropertyOrientation) -> CGSize {
        let width = CVPixelBufferGetWidth(pixels)
        let height = CVPixelBufferGetHeight(pixels)
        switch orientation {
        case .left, .right, .leftMirrored, .rightMirrored:
            return CGSize(width: height, height: width)
        default:
            return CGSize(width: width, height: height)
        }
    }

    private static func matches(_ a: CGRect, _ b: CGRect) -> Bool {
        let overlap = a.intersection(b)
        guard !overlap.isNull else { return false }
        let unionArea = a.width * a.height + b.width * b.height - overlap.width * overlap.height
        return unionArea > 0 && overlap.width * overlap.height / unionArea >= 0.65
    }

    private static func plausible(_ box: CGRect, near center: CGPoint, expected: CGSize) -> Bool {
        let image = CGRect(x: 0, y: 0, width: 1, height: 1)
        let overlap = image.intersection(box)
        return box.width > expected.width * 0.65 && box.width < expected.width * 1.4 &&
            box.height > expected.height * 0.65 && box.height < expected.height * 1.4 &&
            hypot(box.midX - center.x, box.midY - center.y) < max(expected.width, expected.height) * 0.9 &&
            image.contains(CGPoint(x: box.midX, y: box.midY)) &&
            overlap.width >= box.width * 0.7 && overlap.height >= box.height * 0.7
    }

    private static func topLeft(_ box: CGRect) -> CGRect {
        CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
    }
}
