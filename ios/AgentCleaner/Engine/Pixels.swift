import CoreGraphics

/// Tiny grayscale math used to fingerprint pictures and judge sharpness.
enum Pixels {
    static func gray(_ image: CGImage, width: Int, height: Int, quality: CGInterpolationQuality = .low) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: width * height)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = quality
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? buffer : nil
    }

    /// Difference hash: each bit says whether a pixel is brighter than its right-hand neighbour.
    static func code(for image: CGImage) -> UInt64? {
        guard let g = gray(image, width: 9, height: 8) else { return nil }
        var bits: UInt64 = 0
        for row in 0..<8 {
            for col in 0..<8 {
                bits <<= 1
                if g[row * 9 + col] > g[row * 9 + col + 1] { bits |= 1 }
            }
        }
        return bits
    }

    /// Value below which `fraction` of the counts in a histogram fall, as a bin position.
    private static func percentile(_ hist: [Int], total: Int, _ fraction: Double) -> Double {
        let target = Double(total) * fraction
        var running = 0.0
        for (i, c) in hist.enumerated() {
            running += Double(c)
            if running >= target { return Double(i) }
        }
        return Double(hist.count - 1)
    }

    /// Steepness of the sharpest edges (99.5th percentile of the gradient), in grey levels per pixel.
    private static func peakEdge(_ g: [UInt8], side: Int) -> Double {
        var hist = [Int](repeating: 0, count: 1024)
        var total = 0
        for y in 1..<(side - 1) {
            for x in 1..<(side - 1) {
                let i = y * side + x
                let gx = (Int(g[i - side + 1]) + 2 * Int(g[i + 1]) + Int(g[i + side + 1]))
                       - (Int(g[i - side - 1]) + 2 * Int(g[i - 1]) + Int(g[i + side - 1]))
                let gy = (Int(g[i + side - 1]) + 2 * Int(g[i + side]) + Int(g[i + side + 1]))
                       - (Int(g[i - side - 1]) + 2 * Int(g[i - side]) + Int(g[i - side + 1]))
                let mag = Double(gx * gx + gy * gy).squareRoot() / 8 * 2   // two bins per grey level
                hist[min(1023, Int(mag))] += 1
                total += 1
            }
        }
        return percentile(hist, total: total, 0.995) / 2
    }

    /// How steep the sharpest edges stay when the picture is looked at twice as large.
    /// Sharp photos score about 0.67 or more, clearly blurred ones about 0.6 or less,
    /// whatever the scene or sensor noise. Nearly flat pictures (a wall, the sky, a dark room) return nil.
    static func crispness(of image: CGImage) -> Double? {
        let fine = 512, coarse = 256
        guard let g = gray(image, width: fine, height: fine, quality: .high) else { return nil }
        var tones = [Int](repeating: 0, count: 256)
        for v in g { tones[Int(v)] += 1 }
        let spread = percentile(tones, total: g.count, 0.95) - percentile(tones, total: g.count, 0.05)
        if spread < 20 { return nil }
        var half = [UInt8](repeating: 0, count: coarse * coarse)
        for y in 0..<coarse {
            for x in 0..<coarse {
                let a = Int(g[(2 * y) * fine + 2 * x]) + Int(g[(2 * y) * fine + 2 * x + 1])
                let b = Int(g[(2 * y + 1) * fine + 2 * x]) + Int(g[(2 * y + 1) * fine + 2 * x + 1])
                half[y * coarse + x] = UInt8((a + b) / 4)
            }
        }
        let coarsePeak = peakEdge(half, side: coarse)
        if coarsePeak < 1 { return nil }
        return peakEdge(g, side: fine) / coarsePeak
    }
}
