import CoreGraphics
import Foundation

/// Finds circular rims even when the contour is interrupted by the sleeve, hand, or plate lettering.
enum BarbellPlateDetector {
    struct RimColor {
        let red: Double
        let green: Double
        let brightness: Double

        func matches(_ other: RimColor) -> Bool {
            abs(red - other.red) < 0.10 && abs(green - other.green) < 0.10 &&
                abs(brightness - other.brightness) < 0.23
        }
    }
    private struct Edge {
        let x: Int
        let y: Int
        let nx: Double
        let ny: Double
        let strength: Float
    }

    private struct Circle {
        let x: Int
        let y: Int
        let radius: Int
        let votes: Int
    }

    static func candidate(in image: CGImage, near preferred: CGPoint? = nil, expected: CGSize? = nil, color: RimColor? = nil) -> CGRect? {
        let shrink = min(1, 480.0 / Double(max(image.width, image.height)))
        let width = max(1, Int(Double(image.width) * shrink))
        let height = max(1, Int(Double(image.height) * shrink))
        guard min(width, height) >= 40 else { return nil }

        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard rendered else { return nil }

        // Strongest color-channel gradient preserves rims with similar grayscale brightness.
        var edges: [Edge] = []
        var strength = [Float](repeating: 0, count: width * height)
        var nx = strength
        var ny = strength
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let offset = (y * width + x) * 4
                var bestX = 0
                var bestY = 0
                var bestMagnitude = 0
                for channel in 0..<3 {
                    let index = offset + channel
                    let gx = Int(rgba[index + 4]) - Int(rgba[index - 4])
                    let gy = Int(rgba[index + width * 4]) - Int(rgba[index - width * 4])
                    let magnitude = gx * gx + gy * gy
                    if magnitude > bestMagnitude {
                        bestMagnitude = magnitude
                        bestX = gx
                        bestY = gy
                    }
                }
                guard bestMagnitude >= 24 * 24 else { continue }
                let length = sqrt(Double(bestMagnitude))
                let index = y * width + x
                let xDirection = Double(bestX) / length
                let yDirection = Double(bestY) / length
                strength[index] = Float(length)
                nx[index] = Float(xDirection)
                ny[index] = Float(yDirection)
                edges.append(Edge(x: x, y: y, nx: xDirection, ny: yDirection, strength: Float(length)))
            }
        }

        let estimatedRadius = expected.map { $0.width * CGFloat(width) / 2 }
        let minRadius = max(8, Int(estimatedRadius.map { $0 * 0.72 } ?? (CGFloat(min(width, height)) * 0.043)))
        let maxRadius = min(Int(Double(min(width, height)) * 0.42),
                            Int(estimatedRadius.map { $0 * 1.30 } ?? (CGFloat(min(width, height)) * 0.31)))
        guard minRadius <= maxRadius else { return nil }
        var circles: [Circle] = []
        var votes = [UInt16](repeating: 0, count: width * height)
        let preferredX = preferred.map { $0.x * CGFloat(width) }
        let preferredY = preferred.map { $0.y * CGFloat(height) }

        // Gradient-directed voting places possible centers on both sides of each edge.
        // A small center-cell neighborhood then tolerates slight perspective and broken rims.
        for radius in stride(from: minRadius, through: maxRadius, by: 2) {
            votes.withUnsafeMutableBufferPointer { buffer in
                buffer.update(repeating: 0)
                for edge in edges {
                    let dx = edge.nx * Double(radius)
                    let dy = edge.ny * Double(radius)
                    let weight: UInt16 = edge.strength > 65 ? 2 : 1
                    for direction in [-1.0, 1.0] {
                        let x = Int((Double(edge.x) + dx * direction).rounded())
                        let y = Int((Double(edge.y) + dy * direction).rounded())
                        guard x >= radius, x < width - radius, y >= radius, y < height - radius else { continue }
                        if let preferredX, let preferredY,
                           hypot(Double(x) - preferredX, Double(y) - preferredY) > Double(min(width, height)) * 0.23 {
                            continue
                        }
                        buffer[y * width + x] += weight
                    }
                }
            }
            var strongest: [Circle] = []
            for y in stride(from: radius + 1, to: height - radius - 1, by: 2) {
                for x in stride(from: radius + 1, to: width - radius - 1, by: 2) {
                    let i = y * width + x
                    let total = Int(votes[i]) + Int(votes[i - 1]) + Int(votes[i + 1])
                        + Int(votes[i - width]) + Int(votes[i + width])
                    guard total >= 9 else { continue }
                    if let worst = strongest.last, strongest.count >= 10, total <= worst.votes { continue }
                    strongest.append(Circle(x: x, y: y, radius: radius, votes: total))
                    strongest.sort { $0.votes > $1.votes }
                    if strongest.count > 10 { strongest.removeLast() }
                }
            }
            circles.append(contentsOf: strongest)
        }

        var best: (box: CGRect, score: Double)?
        let directions = (0..<64).map { index -> (Double, Double) in
            let angle = Double(index) * 2 * .pi / 64
            return (cos(angle), sin(angle))
        }
        for circle in circles {
            // Verify the complete rim, rather than trusting votes from a single straight edge.
            // A little ellipticity is allowed for imperfectly side-on camera angles.
            for shape in [0.88, 0.94, 1.0, 1.06, 1.12] {
                let radiusX = Double(circle.radius)
                let radiusY = radiusX * shape
                var supported = 0
                var quadrants = [Int](repeating: 0, count: 4)
                var totalAlignment = 0.0
                for index in directions.indices {
                    let (dx, dy) = directions[index]
                    var bestEdge = 0.0
                    for offset in -3...3 {
                        let x = Int((Double(circle.x) + dx * (radiusX + Double(offset))).rounded())
                        let y = Int((Double(circle.y) + dy * (radiusY + Double(offset))).rounded())
                        guard x >= 0, x < width, y >= 0, y < height else { continue }
                        let i = y * width + x
                        guard strength[i] > 25 else { continue }
                        let alignment = abs(Double(nx[i]) * dx + Double(ny[i]) * dy)
                        if alignment >= 0.73 {
                            bestEdge = max(bestEdge, alignment * min(1, Double(strength[i]) / 45))
                        }
                    }
                    if bestEdge >= 0.60 {
                        supported += 1
                        quadrants[index / 16] += 1
                        totalAlignment += bestEdge
                    }
                }
                guard supported >= 42, quadrants.allSatisfy({ $0 >= 7 }) else { continue }

                let box = CGRect(
                    x: (Double(circle.x) - radiusX) / Double(width),
                    y: (Double(circle.y) - radiusY) / Double(height),
                    width: 2 * radiusX / Double(width),
                    height: 2 * radiusY / Double(height)
                )
                guard CGRect(x: 0, y: 0, width: 1, height: 1).contains(box) else { continue }
                let coverage = Double(supported) / 64
                let quality = totalAlignment / 64
                // Foreground plates tend to be larger than weights on the rack.
                let guide = preferred ?? CGPoint(x: 0.5, y: 0.72)
                let distance = hypot(box.midX - guide.x, (box.midY - guide.y) * 1.2)
                let proximity = exp(-pow(distance / (expected == nil ? 0.29 : 0.14), 2))
                // The inside of an actual plate rim usually has a consistent material/color.
                let colors = rimColors(rgba: rgba, width: width, height: height, box: box)
                let consistency = colors.map { fraction(colors, matching: $0) }.max() ?? 0
                if let color, fraction(colors, matching: color) < 0.42 { continue }
                guard consistency >= 0.45 else { continue }
                let score = quality * coverage * pow(radiusX * radiusY, 0.27)
                    * proximity * pow(consistency, 2)
                if score > (best?.score ?? 0) {
                    best = (box, score)
                }
            }
        }
        return best?.box
    }

    static func signature(in image: CGImage, box: CGRect) -> RimColor? {
        let colors = sampleColors(in: image, box: box)
        return colors.max { fraction(colors, matching: $0) < fraction(colors, matching: $1) }
    }

    static func matchesColor(in image: CGImage, box: CGRect, color: RimColor) -> Bool {
        fraction(sampleColors(in: image, box: box), matching: color) >= 0.40
    }

    private static func sampleColors(in image: CGImage, box: CGRect) -> [RimColor] {
        let shrink = min(1, 320.0 / Double(max(image.width, image.height)))
        let width = max(1, Int(Double(image.width) * shrink))
        let height = max(1, Int(Double(image.height) * shrink))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return rendered ? rimColors(rgba: pixels, width: width, height: height, box: box) : []
    }

    private static func rimColors(rgba: [UInt8], width: Int, height: Int, box: CGRect) -> [RimColor] {
        (0..<32).compactMap { index in
            let angle = Double(index) * 2 * .pi / 32
            let x = Int(((box.midX + 0.44 * box.width * cos(angle)) * Double(width)).rounded())
            let y = Int(((box.midY + 0.44 * box.height * sin(angle)) * Double(height)).rounded())
            guard x >= 0, x < width, y >= 0, y < height else { return nil }
            let offset = (y * width + x) * 4
            let r = Double(rgba[offset])
            let g = Double(rgba[offset + 1])
            let b = Double(rgba[offset + 2])
            let total = max(1, r + g + b)
            return RimColor(red: r / total, green: g / total, brightness: total / 765)
        }
    }

    private static func fraction(_ colors: [RimColor], matching reference: RimColor) -> Double {
        Double(colors.filter { reference.matches($0) }.count) / Double(max(1, colors.count))
    }

}
