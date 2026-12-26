import AVFoundation
import SwiftUI
import Vision

typealias BodyJoint = VNHumanBodyPoseObservation.JointName
typealias JointPositions = [BodyJoint: CGPoint]

struct TrainingPose {
    static let bones: [(BodyJoint, BodyJoint)] = [
        (.leftShoulder, .rightShoulder), (.leftHip, .rightHip),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle)
    ]

    private static let joints = Set(bones.flatMap { [$0.0, $0.1] })

    private let request = VNDetectHumanBodyPoseRequest()

    func detect(in handler: VNImageRequestHandler) -> JointPositions {
        guard (try? handler.perform([request])) != nil,
              let observation = request.results?.first,
              let points = try? observation.recognizedPoints(.all) else {
            return [:]
        }
        return points.compactMapValues { point in
            guard point.confidence >= 0.35 else { return nil }
            return CGPoint(x: point.location.x, y: 1 - point.location.y)
        }
        .filter { Self.joints.contains($0.key) }
    }

    static func angle(
        _ joints: JointPositions,
        ratio: CGFloat,
        triplet: (BodyJoint, BodyJoint, BodyJoint)
    ) -> Int? {
        guard ratio > 0, let a = joints[triplet.0], let pivot = joints[triplet.1],
              let b = joints[triplet.2] else { return nil }
        let x1 = (a.x - pivot.x) * ratio
        let y1 = a.y - pivot.y
        let x2 = (b.x - pivot.x) * ratio
        let y2 = b.y - pivot.y
        let length = hypot(x1, y1) * hypot(x2, y2)
        guard length > 0.0001 else { return nil }
        let cosine = (x1 * x2 + y1 * y2) / length
        return Int((acos(min(1, max(-1, cosine))) * 180 / .pi).rounded())
    }
}

struct PoseTimeline {
    static let interval = 0.125

    let frames: [JointPositions]
    let aspectRatio: CGFloat

    nonisolated static func analyze(_ url: URL, duration: Double) async throws -> Self {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 512, height: 512)
        generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 30)
        generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 30)

        let detector = TrainingPose()
        let count = max(1, Int(ceil(duration / interval)))
        var frames: [JointPositions] = []
        var aspectRatio: CGFloat = 0
        for index in 0..<count {
            try Task.checkCancellation()
            let seconds = Double(index) * interval
            let time = CMTime(seconds: seconds, preferredTimescale: 600)
            guard let frame = try? await generator.image(at: time) else {
                frames.append([:])
                continue
            }
            aspectRatio = CGFloat(frame.image.width) / CGFloat(frame.image.height)
            let handler = VNImageRequestHandler(cgImage: frame.image)
            frames.append(detector.detect(in: handler))
        }

        return Self(frames: frames, aspectRatio: aspectRatio)
    }

    func frame(at seconds: Double) -> JointPositions {
        let index = Int((seconds / Self.interval).rounded())
        guard !frames.isEmpty else { return [:] }
        return frames[min(max(index, 0), frames.count - 1)]
    }

    func wristTrail(at seconds: Double) -> [CGPoint] {
        let last = min(Int((seconds / Self.interval).rounded()), frames.count - 1)
        guard last >= 0 else { return [] }
        let range = max(0, last - 8)...last
        let wrist: BodyJoint = frames[last][.rightWrist] != nil ? .rightWrist : .leftWrist
        var trail: [CGPoint] = []
        for index in range {
            if let point = frames[index][wrist] {
                trail.append(point)
            } else {
                trail.removeAll()
            }
        }
        return trail
    }
}

struct PoseOverlay: View {
    var joints: JointPositions
    var aspectRatio: CGFloat
    var trail: [CGPoint] = []

    var body: some View {
        Canvas { context, size in
            guard aspectRatio > 0, size.height > 0 else { return }
            let width = min(size.width, size.height * aspectRatio)
            let height = width / aspectRatio
            let origin = CGPoint(x: (size.width - width) / 2, y: (size.height - height) / 2)

            func project(_ point: CGPoint) -> CGPoint {
                CGPoint(x: origin.x + width * point.x, y: origin.y + height * point.y)
            }

            var bones = Path()
            for (start, end) in TrainingPose.bones {
                guard let first = joints[start], let second = joints[end] else { continue }
                bones.move(to: project(first))
                bones.addLine(to: project(second))
            }
            context.stroke(bones, with: .color(.black.opacity(0.75)), style: .init(lineWidth: 5, lineCap: .round))
            context.stroke(bones, with: .color(DemoTheme.accent), style: .init(lineWidth: 2.5, lineCap: .round))

            for point in joints.values {
                let position = project(point)
                let circle = CGRect(x: position.x - 3, y: position.y - 3, width: 6, height: 6)
                context.fill(Path(ellipseIn: circle), with: .color(.white))
            }

            if let first = trail.first, trail.count > 1 {
                var trace = Path()
                trace.move(to: project(first))
                for point in trail.dropFirst() {
                    trace.addLine(to: project(point))
                }
                context.stroke(trace, with: .color(.yellow), style: .init(lineWidth: 2.5, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
