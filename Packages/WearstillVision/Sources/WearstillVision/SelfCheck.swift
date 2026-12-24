import CoreGraphics
import Foundation

/// Core ML can return wrong numbers on some processors without any error (it does on Intel GPUs).
/// This runs every network on a fixed, computed picture and compares with answers from a trusted CPU run.
public struct SelfCheck: Codable, Sendable {
    public struct Golden: Codable, Sendable { public var instance: [Float]; public var semantics: [Float]; public var maskArea: Float }
    public var instance, semantics, maskArea: Float
    public var passed: Bool { instance > 0.98 && semantics > 0.97 && abs(maskArea - 1) < 0.08 }

    static func picture() -> (Raster, DetectedGarment) {
        let n = 640
        var r = Raster(width: n, height: n), m = Plane(width: n, height: n)
        for y in 0..<n { for x in 0..<n {
            let i = (y * n + x) * 4, inside = x > 170 && x < 470 && y > 140 && y < 520
            let stripe = (y / 24) % 2 == 0, c: (Int, Int, Int) = inside ? (stripe ? (168, 44, 52) : (232, 226, 210)) : (96 + x / 16, 120 + y / 16, 108)
            r.pixels[i] = UInt8(c.0); r.pixels[i + 1] = UInt8(c.1); r.pixels[i + 2] = UInt8(c.2); r.pixels[i + 3] = 255
            m[x, y] = inside ? 1 : 0
        } }
        return (r, DetectedGarment(id: UUID(), slot: .upper, mask: m, bounds: CGRect(x: 171, y: 141, width: 299, height: 379), segmentationScore: 1, isPartial: false))
    }

    public static func measure(_ models: VisionModels) throws -> Golden {
        let (r, g) = picture()
        let d = try GarmentDescriber(models: models).describe(r, g)
        let s = GarmentSegmenter(models: models)
        let best = try s.decode(s.encode(r, r.cgImage), positive: [CGPoint(x: 320, y: 330), CGPoint(x: 250, y: 220), CGPoint(x: 400, y: 450)], negative: [CGPoint(x: 60, y: 60)]).max { $0.score < $1.score }!
        return Golden(instance: d.instance, semantics: d.semantics, maskArea: Float(best.logits.v.filter { $0 > 0 }.count))
    }

    public static func run(_ models: VisionModels, golden: Golden) throws -> SelfCheck {
        let now = try measure(models)
        return SelfCheck(instance: GarmentMatcher.dot(now.instance, golden.instance) / 2, semantics: GarmentMatcher.dot(now.semantics, golden.semantics), maskArea: now.maskArea / max(1, golden.maskArea))
    }
}
