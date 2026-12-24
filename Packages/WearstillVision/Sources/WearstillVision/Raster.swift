import Accelerate
import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum VisionError: LocalizedError {
    case unreadableImage, noPerson, modelMissing(String), modelOutput(String)
    public var errorDescription: String? {
        switch self {
        case .unreadableImage: "That photo could not be read."
        case .noPerson: "No person was found in this photo. Try one where your whole outfit is visible."
        case .modelMissing(let name): "The \(name) model is missing from the app. Run Tools/setup_models.sh and rebuild."
        case .modelOutput(let what): "The vision model returned something unexpected (\(what))."
        }
    }
}

/// RGBA, 8 bits, premultiplied, top-left origin.
public struct Raster: Sendable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt8]

    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static let info = CGImageAlphaInfo.premultipliedLast.rawValue

    public init(width: Int, height: Int) {
        self.width = width; self.height = height
        pixels = [UInt8](repeating: 0, count: width * height * 4)
    }

    /// Draws `rect` of `image` (in image pixels, top-left origin) into a new raster.
    public init(_ image: CGImage, rect: CGRect? = nil, width: Int, height: Int, background: (UInt8, UInt8, UInt8)? = nil) {
        self.init(width: width, height: height)
        let r = rect ?? CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let sx = CGFloat(width) / r.width, sy = CGFloat(height) / r.height
        pixels.withUnsafeMutableBytes { p in
            let c = CGContext(data: p.baseAddress, width: width, height: height, bitsPerComponent: 8,
                              bytesPerRow: width * 4, space: Self.space, bitmapInfo: Self.info)!
            if let b = background {
                c.setFillColor(CGColor(srgbRed: CGFloat(b.0) / 255, green: CGFloat(b.1) / 255, blue: CGFloat(b.2) / 255, alpha: 1))
                c.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
            c.interpolationQuality = .high
            let h = CGFloat(image.height) * sy
            c.draw(image, in: CGRect(x: -r.minX * sx, y: CGFloat(height) - h + r.minY * sy, width: CGFloat(image.width) * sx, height: h))
        }
    }

    public var cgImage: CGImage {
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: Self.space, bitmapInfo: CGBitmapInfo(rawValue: Self.info), provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    func mirrored() -> Raster {
        var out = self
        for y in 0..<height { for x in 0..<width {
            let a = (y * width + x) * 4, b = (y * width + width - 1 - x) * 4
            for k in 0..<4 { out.pixels[a + k] = pixels[b + k] }
        } }
        return out
    }

    func pixelBuffer() throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &buffer)
        guard let buffer else { throw VisionError.modelOutput("pixel buffer") }
        CVPixelBufferLockBaseAddress(buffer, []); defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        pixels.withUnsafeBufferPointer { p in
            for y in 0..<height { for x in 0..<width {
                let s = (y * width + x) * 4, d = y * stride + x * 4
                base[d] = p[s + 2]; base[d + 1] = p[s + 1]; base[d + 2] = p[s]; base[d + 3] = 255
            } }
        }
        return buffer
    }
}

/// Single-channel float image, 0...1 for masks.
public struct Plane: Sendable {
    public let width: Int
    public let height: Int
    public var v: [Float]

    public init(width: Int, height: Int, fill: Float = 0) {
        self.width = width; self.height = height; v = [Float](repeating: fill, count: width * height)
    }

    @inline(__always) public subscript(x: Int, y: Int) -> Float {
        get { v[y * width + x] } set { v[y * width + x] = newValue }
    }

    public var area: Float { vDSP.sum(v) }

    public func resized(width w: Int, height h: Int) -> Plane {
        var out = Plane(width: w, height: h)
        var src = v
        src.withUnsafeMutableBytes { s in
            out.v.withUnsafeMutableBytes { d in
                var a = vImage_Buffer(data: s.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
                var b = vImage_Buffer(data: d.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w * 4)
                vImageScale_PlanarF(&a, &b, nil, vImage_Flags(kvImageHighQualityResampling))
            }
        }
        return out
    }

    public func blurred(radius: Int) -> Plane {
        let n = UInt32(radius * 2 + 1)
        let kernel = [Float](repeating: 1 / Float(n), count: Int(n))
        var out = self, tmp = self
        for _ in 0..<2 {
            out.v.withUnsafeMutableBytes { o in tmp.v.withUnsafeMutableBytes { t in
                var a = vImage_Buffer(data: o.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
                var b = vImage_Buffer(data: t.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
                vImageConvolve_PlanarF(&a, &b, nil, 0, 0, kernel, 1, n, 0, vImage_Flags(kvImageEdgeExtend))
                vImageConvolve_PlanarF(&b, &a, nil, 0, 0, kernel, n, 1, 0, vImage_Flags(kvImageEdgeExtend))
            } }
        }
        return out
    }

    /// Mean value inside a disc; 0 outside the image.
    public func mean(around p: CGPoint, radius: Int) -> Float {
        var sum: Float = 0, n: Float = 0
        for dy in -radius...radius { for dx in -radius...radius where dx * dx + dy * dy <= radius * radius {
            let x = Int(p.x) + dx, y = Int(p.y) + dy
            n += 1
            if x >= 0, y >= 0, x < width, y < height { sum += self[x, y] }
        } }
        return n > 0 ? sum / n : 0
    }

    public func bounds(threshold: Float = 0.5) -> CGRect? {
        var x0 = width, y0 = height, x1 = -1, y1 = -1
        for y in 0..<height { for x in 0..<width where v[y * width + x] > threshold {
            if x < x0 { x0 = x }; if x > x1 { x1 = x }; if y < y0 { y0 = y }; if y > y1 { y1 = y }
        } }
        return x1 < 0 ? nil : CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }

    /// Drops specks: keeps connected regions at least `fraction` of the largest one.
    func keepingLargeComponents(fraction: Float = 0.06) -> Plane {
        var label = [Int32](repeating: 0, count: v.count), sizes: [Int] = [0], stack: [Int] = []
        for start in v.indices where v[start] > 0.5 && label[start] == 0 {
            let id = Int32(sizes.count); var n = 0
            stack.append(start); label[start] = id
            while let i = stack.popLast() {
                n += 1
                let x = i % width, y = i / width
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < width && ny < height {
                    let j = ny * width + nx
                    if v[j] > 0.5, label[j] == 0 { label[j] = id; stack.append(j) }
                }
            }
            sizes.append(n)
        }
        let need = Float(sizes.max() ?? 0) * fraction
        var out = self
        for i in v.indices where label[i] > 0 && Float(sizes[Int(label[i])]) < need { out.v[i] = 0 }
        // Soft edge pixels stay only next to a kept region.
        let near = Plane(width: width, height: height, values: label.map { $0 > 0 && Float(sizes[Int($0)]) >= need ? 1 : 0 }).blurred(radius: 2)
        for i in out.v.indices where near.v[i] < 0.01 { out.v[i] = 0 }
        return out
    }

    init(width: Int, height: Int, values: [Float]) { self.width = width; self.height = height; v = values }

    static func iou(_ a: Plane, _ b: Plane) -> Float {
        var i: Float = 0, u: Float = 0
        for k in a.v.indices { i += min(a.v[k], b.v[k]); u += max(a.v[k], b.v[k]) }
        return u > 0 ? i / u : 0
    }
}

public enum ImageFile {
    /// Decodes with the EXIF orientation applied, longest side at most `maxSide`. No metadata survives.
    public static func load(_ data: Data, maxSide: Int = 2048) throws -> CGImage {
        guard let s = CGImageSourceCreateWithData(data as CFData, nil),
              let i = CGImageSourceCreateThumbnailAtIndex(s, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: maxSide] as CFDictionary)
        else { throw VisionError.unreadableImage }
        return i
    }

    /// When the photo was taken, from its own record. Nil if missing or in the future.
    public static func captureDate(_ data: Data, now: Date = .now) -> Date? {
        guard let s = CGImageSourceCreateWithData(data as CFData, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any],
              let e = p[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let t = e[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: t).flatMap { $0 <= now ? $0 : nil }
    }

    /// Encodes pixels only: no EXIF, no location.
    public static func encode(_ image: CGImage, png: Bool, quality: Double = 0.85) -> Data {
        let data = NSMutableData()
        let type = (png ? UTType.png : UTType.jpeg).identifier as CFString
        guard let d = CGImageDestinationCreateWithData(data, type, 1, nil) else { return Data() }
        CGImageDestinationAddImage(d, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        CGImageDestinationFinalize(d)
        return data as Data
    }
}
