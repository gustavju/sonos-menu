import SwiftUI
import AppKit

struct ArtworkThemeExtractor {
    
    private let sampleSize = 64
    // Coarser buckets group visually similar shades together. Fine-grained
    // buckets made detailed, colorful covers look like they had no dominant
    // color and caused an unnecessary gray fallback.
    private let bucketSize = 16 // 16 buckets per channel
    
    struct Bucket: Hashable {
        let r: Int
        let g: Int
        let b: Int
    }

    private struct BucketStats {
        var count = 0
        var saturationTotal = 0.0
        var valueTotal = 0.0

        var score: Double {
            // Logarithmic population weighting prevents a large, muted
            // background from always beating a smaller but vivid cover color.
            let averageSaturation = saturationTotal / Double(count)
            let averageValue = valueTotal / Double(count)
            return log(Double(count) + 1) * (0.35 + averageSaturation) * (0.6 + averageValue * 0.4)
        }
    }
    
    func extract(from image: NSImage) -> ArtworkTheme {
        guard let pixels = samplePixels(from: image) else {
            return .default
        }
        
        let vibrant = findVibrantColor(in: pixels)
        return buildTheme(from: vibrant)
    }
    
    // MARK: - Sampling
    
    private func samplePixels(from image: NSImage) -> [UInt8]? {
        
        guard let cgImage = image.cgImage(
            forProposedRect: nil,
            context: nil,
            hints: nil
        ) else {
            return nil
        }
        
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        
        guard let context = CGContext(
            data: nil,
            width: sampleSize,
            height: sampleSize,
            bitsPerComponent: 8,
            bytesPerRow: sampleSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        
        context.interpolationQuality = .high
        
        context.draw(
            cgImage,
            in: CGRect(
                x: 0,
                y: 0,
                width: sampleSize,
                height: sampleSize
            )
        )
        
        guard let data = context.data else {
            return nil
        }
        
        let count = sampleSize * sampleSize * 4
        
        let buffer = data.bindMemory(to: UInt8.self, capacity: count)
        
        return Array(UnsafeBufferPointer(start: buffer, count: count))
    }
    
    
    // MARK: - Vibrant extraction
    
    private func findVibrantColor(in pixels: [UInt8]) -> SIMD3<Double> {
        
        var buckets: [Bucket: BucketStats] = [:]
        
        for pixel in stride(from: 0, to: pixels.count, by: 4) {
            
            let r = Double(pixels[pixel]) / 255
            let g = Double(pixels[pixel + 1]) / 255
            let b = Double(pixels[pixel + 2]) / 255
            
            let hsv = rgbToHSV(r: r, g: g, b: b)
            
            guard hsv.v > 0.15,
                  hsv.v < 0.9,
                  hsv.s > 0.25 else {
                continue
            }
            
            let bucket = Bucket(
                r: Int(pixels[pixel]) / bucketSize,
                g: Int(pixels[pixel + 1]) / bucketSize,
                b: Int(pixels[pixel + 2]) / bucketSize
            )
            
            buckets[bucket, default: BucketStats()].count += 1
            buckets[bucket, default: BucketStats()].saturationTotal += hsv.s
            buckets[bucket, default: BucketStats()].valueTotal += hsv.v
        }
        
        guard let winner = buckets.max(by: { $0.value.score < $1.value.score }) else {
            return neutralColor(in: pixels)
        }
        
        let r = (Double(winner.key.r * bucketSize) + Double(bucketSize) / 2) / 255
        let g = (Double(winner.key.g * bucketSize) + Double(bucketSize) / 2) / 255
        let b = (Double(winner.key.b * bucketSize) + Double(bucketSize) / 2) / 255
        
        return boostSaturation(
            color: SIMD3(r, g, b),
            amount: 1.15
        )
    }

    private func neutralColor(in pixels: [UInt8]) -> SIMD3<Double> {
        var luminanceTotal = 0.0
        var alphaTotal = 0.0

        for pixel in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[pixel + 3]) / 255
            guard alpha > 0.05 else { continue }

            let r = Double(pixels[pixel]) / 255
            let g = Double(pixels[pixel + 1]) / 255
            let b = Double(pixels[pixel + 2]) / 255
            luminanceTotal += (0.299 * r + 0.587 * g + 0.114 * b) * alpha
            alphaTotal += alpha
        }

        guard alphaTotal > 0 else {
            return SIMD3(0.45, 0.45, 0.45)
        }

        let luminance = luminanceTotal / alphaTotal
        return SIMD3(repeating: luminance)
    }
    
    // MARK: - Theme generation
    
    private func buildTheme(from vibrantRGB: SIMD3<Double>) -> ArtworkTheme {
        let accentRGB = normalizedAccent(vibrantRGB)

        let vibrant = Color(
            red: accentRGB.x,
            green: accentRGB.y,
            blue: accentRGB.z
        )
        
        let background = shade(vibrantRGB, factor: 0.20)
        
        let secondaryBackground = shade(vibrantRGB, factor: 0.32)
        
        let sourceLuma =
        0.299 * vibrantRGB.x +
        0.587 * vibrantRGB.y +
        0.114 * vibrantRGB.z
        
        // The popover renders a much darker shade of the sampled artwork color.
        // Choose foreground contrast against that displayed background, not the
        // original (often bright) album artwork.
        let backgroundLuma = sourceLuma * 0.20
        let foreground: Color = backgroundLuma > 0.55 ? .black : .white
        
        return ArtworkTheme(
            vibrant: vibrant,
            background: background,
            secondaryBackground: secondaryBackground,
            foreground: foreground
        )
    }
    
    // MARK: - Color helpers
    
    private func shade(
        _ color: SIMD3<Double>,
        factor: Double
    ) -> Color {
        
        Color(
            red: color.x * factor,
            green: color.y * factor,
            blue: color.z * factor
        )
    }
    
    private func boostSaturation(
        color: SIMD3<Double>,
        amount: Double
    ) -> SIMD3<Double> {
        
        var hsv = rgbToHSV(
            r: color.x,
            g: color.y,
            b: color.z
        )
        
        hsv.s = min(hsv.s * amount, 1.0)
        
        return hsvToRGB(
            h: hsv.h,
            s: hsv.s,
            v: hsv.v
        )
    }

    /// Keeps controls visible when a cover's dominant hue is very dark. The
    /// background still uses the unmodified sampled color, so the accent stays
    /// visually tied to the artwork without disappearing into the popover.
    private func normalizedAccent(_ color: SIMD3<Double>) -> SIMD3<Double> {
        var hsv = rgbToHSV(r: color.x, g: color.y, b: color.z)

        // Hue is undefined for grayscale artwork. Adding saturation in that
        // state turns the default hue (zero) into an unintended red/peach.
        // Keep neutral covers neutral while still lifting their brightness.
        if hsv.s < 0.12 {
            let brightness = max(hsv.v, 0.68)
            return SIMD3(repeating: brightness)
        }

        hsv.s = max(hsv.s, 0.45)
        hsv.v = max(hsv.v, 0.68)
        return hsvToRGB(h: hsv.h, s: hsv.s, v: hsv.v)
    }
    
    private func rgbToHSV(
        r: Double,
        g: Double,
        b: Double
    ) -> (h: Double, s: Double, v: Double) {
        
        let maxC = max(r, g, b)
        let minC = min(r, g, b)
        let delta = maxC - minC
        
        let v = maxC
        let s = maxC == 0 ? 0 : delta / maxC
        
        var h = 0.0
        
        if delta != 0 {
            if maxC == r {
                h = (g - b) / delta + (g < b ? 6 : 0)
            } else if maxC == g {
                h = (b - r) / delta + 2
            } else {
                h = (r - g) / delta + 4
            }
            
            h /= 6
        }
        
        return (h, s, v)
    }
    
    private func hsvToRGB(
        h: Double,
        s: Double,
        v: Double
    ) -> SIMD3<Double> {
        
        guard s > 0 else {
            return SIMD3(v, v, v)
        }
        
        let i = floor(h * 6)
        let f = h * 6 - i
        
        let p = v * (1 - s)
        let q = v * (1 - f * s)
        let t = v * (1 - (1 - f) * s)
        
        switch Int(i) % 6 {
        case 0: return SIMD3(v, t, p)
        case 1: return SIMD3(q, v, p)
        case 2: return SIMD3(p, v, t)
        case 3: return SIMD3(p, q, v)
        case 4: return SIMD3(t, p, v)
        default: return SIMD3(v, p, q)
        }
    }
}
