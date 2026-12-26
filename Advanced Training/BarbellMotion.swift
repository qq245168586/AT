import Foundation
import CoreGraphics

struct BarbellCaptureSettings: Codable, Hashable {
    var weightKG: Double?
    var targetReps = 5
    var plateDiameterCM = 45.0
}

struct BarbellCaptureSeed: Hashable {
    let box: CGRect
    let settings: BarbellCaptureSettings

    func hash(into hasher: inout Hasher) {
        hasher.combine(box.origin.x)
        hasher.combine(box.origin.y)
        hasher.combine(box.width)
        hasher.combine(box.height)
        hasher.combine(settings)
    }
}

struct BarbellRepetition: Identifiable {
    let startTime: Double
    let peakTime: Double
    let completedAt: Double
    let meanVelocityPixels: Double

    var id: Double { startTime }
}

/// Counts substantial upward phases and requires descent before counting another one.
struct BarbellRepCounter {
    private var bottom: BarbellSample?
    private var peak: BarbellSample?
    private var lastCompletedPeak: BarbellSample?
    private var lastTime: Double?
    private var recent: [BarbellSample] = []
    private(set) var repetitions: [BarbellRepetition] = []

    mutating func append(_ sample: BarbellSample, plateHeight: CGFloat, videoHeight: CGFloat) {
        let height = max(plateHeight, 0.025)
        guard height.isFinite, videoHeight > 0 else { return }

        if let lastTime, sample.time - lastTime > 0.25 {
            bottom = nil
            peak = nil
            lastCompletedPeak = nil
            recent.removeAll()
        }
        lastTime = sample.time
        recent.append(sample)
        recent.removeAll { sample.time - $0.time > 0.55 }

        let y = sample.center.y
        let noise = height * 0.025
        let startRise = height * 0.10
        let travelRequired = height * 0.36
        let descent = height * 0.10

        if let completedPeak = lastCompletedPeak {
            if y - completedPeak.center.y >= travelRequired * 0.70 {
                lastCompletedPeak = nil
                bottom = sample
            }
            return
        }

        guard let low = bottom else {
            bottom = sample
            return
        }

        if let high = peak {
            if y < high.center.y - noise {
                peak = sample
                return
            }

            let travel = low.center.y - high.center.y
            let duration = high.time - low.time
            let reversed = y - high.center.y > descent
            // A brief catch or pause terminates the explosive ascent (e.g. a clean);
            // a subsequent stand-up remains part of that completed repetition.
            let heldAtTop = sample.time - high.time >= 0.22

            if travel >= travelRequired, duration >= 0.10, reversed || heldAtTop {
                repetitions.append(BarbellRepetition(
                    startTime: low.time, peakTime: high.time, completedAt: sample.time,
                    meanVelocityPixels: travel * videoHeight / duration
                ))
                bottom = nil
                peak = nil
                lastCompletedPeak = high
                if y - high.center.y >= travelRequired * 0.70 {
                    lastCompletedPeak = nil
                    bottom = sample
                }
            } else if reversed && travel < travelRequired {
                bottom = sample
                peak = nil
            }
        } else if low.center.y - y >= startRise {
            let localBottom = recent.max { $0.center.y < $1.center.y } ?? low
            guard localBottom.center.y - y >= startRise * 0.8 else {
                bottom = sample
                return
            }
            bottom = recent.last { $0.center.y >= localBottom.center.y - noise } ?? localBottom
            peak = sample
        } else if y >= low.center.y - noise {
            // Keep the last sample near the bottom so rest time is excluded.
            bottom = sample
        }
    }

}

extension BarbellAnalysis {
    func repetitions() -> [BarbellRepetition] {
        guard let first = samples.first else { return [] }
        var counter = BarbellRepCounter()
        for sample in samples {
            counter.append(sample, plateHeight: first.box.height, videoHeight: size.height)
        }
        return counter.repetitions
    }
}
