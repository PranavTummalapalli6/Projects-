import CoreGraphics
import Foundation

/// Where a piece sits on the body. Raw values are also the drawing order on The Form.
public enum GarmentSlot: String, Codable, CaseIterable, Sendable {
    case lower, full, upper, outer
    public var layer: Int { Self.allCases.firstIndex(of: self)! }
    public var title: String {
        switch self { case .lower: "Bottom"; case .full: "One-piece"; case .upper: "Top"; case .outer: "Outer layer" }
    }
    /// Tops and outer layers can be the same garment on different days (a shirt worn open over a tee).
    public var family: String { switch self { case .lower: "lower"; case .full: "full"; case .upper, .outer: "upper" } }
}

/// One visible piece of clothing in one photograph.
public struct DetectedGarment: Identifiable, Sendable {
    public let id: UUID
    public var slot: GarmentSlot
    /// Soft mask in working-image pixels.
    public var mask: Plane
    public var bounds: CGRect
    public var segmentationScore: Float
    /// Cut off by the photo's edge or largely hidden.
    public var isPartial: Bool
    public var descriptor: GarmentDescriptor?
}

public struct LabColor: Codable, Sendable, Equatable {
    public var l, a, b: Float
    public init(l: Float, a: Float, b: Float) { self.l = l; self.a = a; self.b = b }
    public func distance(to o: LabColor) -> Float { sqrt(pow(l - o.l, 2) + pow(a - o.a, 2) + pow(b - o.b, 2)) }

    init(r: UInt8, g: UInt8, b: UInt8) {
        let R = Self.linear[Int(r)], G = Self.linear[Int(g)], B = Self.linear[Int(b)]
        let x = (0.4124 * R + 0.3576 * G + 0.1805 * B) / 0.95047
        let y = 0.2126 * R + 0.7152 * G + 0.0722 * B
        let z = (0.0193 * R + 0.1192 * G + 0.9505 * B) / 1.08883
        func f(_ t: Float) -> Float { t > 0.008856 ? cbrtf(t) : 7.787 * t + 16 / 116 }
        self.init(l: 116 * f(y) - 16, a: 500 * (f(x) - f(y)), b: 200 * (f(y) - f(z)))
    }
    private static let linear: [Float] = (0..<256).map { let c = Float($0) / 255; return c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4) }

    public var name: String {
        let c = hypot(a, b)
        if l < 22, c < 14 { return "Black" }
        if c < 9 { return l < 38 ? "Charcoal" : l < 78 ? "Grey" : "White" }
        let h = (atan2(b, a) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
        switch h {
        case 0..<25, 345...360: return l > 65 ? "Pink" : l < 32 ? "Burgundy" : "Red"
        case 25..<50: return l < 45 ? "Brown" : l > 70 && c < 35 ? "Blush" : c < 28 ? "Taupe" : "Red"
        case 50..<75: return l < 45 ? "Brown" : c < 32 ? "Beige" : "Orange"
        case 75..<105: return c < 28 ? (l > 82 ? "Cream" : l < 45 ? "Olive" : "Beige") : l < 50 ? "Olive" : "Yellow"
        case 105..<130: return "Olive"
        case 130..<185: return "Green"
        case 185..<235: return "Teal"
        case 235..<300: return l < 28 ? "Navy" : l > 68 ? "Light blue" : "Blue"
        default: return l > 65 ? "Pink" : "Purple"
        }
    }
}

public struct CategoryGuess: Codable, Sendable, Equatable {
    public var name: String
    public var confidence: Float
}

/// Everything recognition compares. Versions travel with the numbers so that embeddings from
/// different models or preprocessing are never compared with each other.
public struct GarmentDescriptor: Codable, Sendable {
    public static let preprocessing = "crop-gray-224/v1"
    public var instanceVersion = VisionModels.instanceVersion
    public var semanticsVersion = VisionModels.semanticsVersion
    public var preprocessing = GarmentDescriptor.preprocessing
    /// CLS and masked patch mean (384 + 384), each unit length.
    public var instance: [Float]
    /// The same for the mirrored image: selfies in a mirror flip logos and plackets.
    public var instanceMirrored: [Float]
    public var semantics: [Float]
    public var histogram: [Float]
    public var color: LabColor
    public var categories: [CategoryGuess]

    public init(instance: [Float], instanceMirrored: [Float], semantics: [Float], histogram: [Float], color: LabColor, categories: [CategoryGuess]) {
        self.instance = instance; self.instanceMirrored = instanceMirrored; self.semantics = semantics
        self.histogram = histogram; self.color = color; self.categories = categories
    }

    public func isComparable(to o: GarmentDescriptor) -> Bool {
        instanceVersion == o.instanceVersion && semanticsVersion == o.semanticsVersion && preprocessing == o.preprocessing
    }
}

extension DetectedGarment {
    /// The piece on its own with a transparent background, for wardrobe cards.
    public func cutout(from photo: Raster, maxSide: Int = 640) -> CGImage {
        let pad = max(bounds.width, bounds.height) * 0.03
        let r = bounds.insetBy(dx: -pad, dy: -pad).intersection(CGRect(x: 0, y: 0, width: photo.width, height: photo.height)).integral
        var out = Raster(width: Int(r.width), height: Int(r.height))
        for y in 0..<out.height { for x in 0..<out.width {
            let s = (y + Int(r.minY)) * photo.width + x + Int(r.minX), d = (y * out.width + x) * 4, m = mask.v[s]
            for k in 0..<3 { out.pixels[d + k] = UInt8(Float(photo.pixels[s * 4 + k]) * m) }
            out.pixels[d + 3] = UInt8(m * 255)
        } }
        let k = min(1, CGFloat(maxSide) / max(r.width, r.height))
        return k == 1 ? out.cgImage : Raster(out.cgImage, width: max(1, Int(r.width * k)), height: max(1, Int(r.height * k))).cgImage
    }
}
