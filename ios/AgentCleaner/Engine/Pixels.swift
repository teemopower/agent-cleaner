import CoreGraphics

/// Tiny grayscale math used to fingerprint pictures and judge sharpness.
enum Pixels {
    static func gray(_ image: CGImage, width: Int, height: Int) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: width * height)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .low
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

    /// Variance of a Laplacian filter. Low numbers mean few crisp edges.
    static func crispness(of image: CGImage) -> Double? {
        let side = 48
        guard let g = gray(image, width: side, height: side) else { return nil }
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
}
