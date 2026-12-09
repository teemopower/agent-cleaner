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

    private static func edgeEnergy(_ g: [UInt8], side: Int) -> Double {
        var sum = 0.0, sumSquares = 0.0, n = 0.0
        for y in 1..<(side - 1) {
            for x in 1..<(side - 1) {
                let i = y * side + x
                let v = Double(Int(g[i - 1]) + Int(g[i + 1]) + Int(g[i - side]) + Int(g[i + side]) - 4 * Int(g[i]))
                sum += v; sumSquares += v * v; n += 1
            }
        }
        let mean = sum / n
        return sumSquares / n - mean * mean
    }

    /// How much fine detail the picture keeps compared with its coarser shape.
    /// Sharp photos score about 0.35 or more, clearly blurred ones about 0.2 or less,
    /// whatever the scene. Nearly flat pictures (a wall, the sky, a dark room) return nil.
    static func crispness(of image: CGImage) -> Double? {
        let fine = 192, coarse = 96
        guard let g = gray(image, width: fine, height: fine, quality: .high) else { return nil }
        var half = [UInt8](repeating: 0, count: coarse * coarse)
        for y in 0..<coarse {
            for x in 0..<coarse {
                let a = Int(g[(2 * y) * fine + 2 * x]) + Int(g[(2 * y) * fine + 2 * x + 1])
                let b = Int(g[(2 * y + 1) * fine + 2 * x]) + Int(g[(2 * y + 1) * fine + 2 * x + 1])
                half[y * coarse + x] = UInt8((a + b) / 4)
            }
        }
        let fineEnergy = edgeEnergy(g, side: fine)
        let coarseEnergy = edgeEnergy(half, side: coarse)
        if fineEnergy < 3 || coarseEnergy < 0.5 { return nil }
        return fineEnergy / coarseEnergy
    }
}
