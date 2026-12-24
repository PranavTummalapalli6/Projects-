import CoreGraphics

/// Tints each mask and marks landmarks, for judging segmentation by eye.
public enum DebugOverlay {
    public static func draw(_ a: OutfitAnalysis) -> CGImage {
        var r = a.raster
        let tint: [GarmentSlot: (Float, Float, Float)] = [.upper: (230, 60, 60), .lower: (50, 90, 235), .outer: (240, 170, 20), .full: (170, 60, 220)]
        for g in a.garments {
            let c = tint[g.slot]!
            for i in g.mask.v.indices where g.mask.v[i] > 0.02 {
                let m = g.mask.v[i] * 0.55
                r.pixels[i * 4] = UInt8(Float(r.pixels[i * 4]) * (1 - m) + c.0 * m)
                r.pixels[i * 4 + 1] = UInt8(Float(r.pixels[i * 4 + 1]) * (1 - m) + c.1 * m)
                r.pixels[i * 4 + 2] = UInt8(Float(r.pixels[i * 4 + 2]) * (1 - m) + c.2 * m)
            }
        }
        for p in a.pose.points.values {
            for dy in -5...5 { for dx in -5...5 {
                let x = Int(p.x) + dx, y = Int(p.y) + dy
                if x >= 0, y >= 0, x < r.width, y < r.height { let k = (y * r.width + x) * 4; r.pixels[k] = 0; r.pixels[k + 1] = 255; r.pixels[k + 2] = 120 }
            } }
        }
        return r.cgImage
    }
}
