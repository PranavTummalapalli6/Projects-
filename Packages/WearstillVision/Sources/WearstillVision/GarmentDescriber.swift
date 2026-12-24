import CoreGraphics
import CoreML
import Foundation

/// Turns a cut-out into numbers: instance embedding, fashion embedding, colour and category.
struct GarmentDescriber {
    let models: VisionModels
    static let size = 224

    /// The garment alone on mid grey, centred in a square, so background and skin cannot influence matching.
    static func crop(_ image: Raster, _ g: DetectedGarment) -> (Raster, Plane) {
        let side = max(g.bounds.width, g.bounds.height) * 1.06
        let r = CGRect(x: g.bounds.midX - side / 2, y: g.bounds.midY - side / 2, width: side, height: side)
        let step = side / CGFloat(size), sub = max(1, min(4, Int(step.rounded(.up))))
        var out = Raster(width: size, height: size), mask = Plane(width: size, height: size)
        for y in 0..<size { for x in 0..<size {
            var c = (Float(0), Float(0), Float(0)), a: Float = 0
            for j in 0..<sub { for i in 0..<sub {
                let sx = Int(r.minX + (CGFloat(x) + (CGFloat(i) + 0.5) / CGFloat(sub)) * step)
                let sy = Int(r.minY + (CGFloat(y) + (CGFloat(j) + 0.5) / CGFloat(sub)) * step)
                guard sx >= 0, sy >= 0, sx < image.width, sy < image.height else { continue }
                let m = g.mask[sx, sy], k = (sy * image.width + sx) * 4
                c.0 += Float(image.pixels[k]) * m; c.1 += Float(image.pixels[k + 1]) * m; c.2 += Float(image.pixels[k + 2]) * m; a += m
            } }
            let n = Float(sub * sub), k = (y * size + x) * 4, rest = (1 - a / n) * 127
            out.pixels[k] = UInt8(c.0 / n + rest); out.pixels[k + 1] = UInt8(c.1 / n + rest); out.pixels[k + 2] = UInt8(c.2 / n + rest); out.pixels[k + 3] = 255
            mask[x, y] = a / n
        } }
        return (out, mask)
    }

    func describe(_ image: Raster, _ g: DetectedGarment) throws -> GarmentDescriptor {
        let (crop, mask) = Self.crop(image, g)
        let straight = try instance(crop, mask)
        var flippedMask = mask
        for y in 0..<Self.size { for x in 0..<Self.size { flippedMask[x, y] = mask[Self.size - 1 - x, y] } }
        let mirrored = try instance(crop.mirrored(), flippedMask)
        let out = try models.semantics.prediction(from: MLDictionaryFeatureProvider(dictionary: ["image": crop.pixelBuffer()]))
        guard let sem = try out.featureValue(for: "embedding")?.multiArrayValue?.floats() else { throw VisionError.modelOutput("fashion embedding") }
        let (hist, color) = Self.colour(crop, mask)
        return GarmentDescriptor(instance: straight, instanceMirrored: mirrored, semantics: sem, histogram: hist, color: color, categories: classify(sem, slot: g.slot))
    }

    private func instance(_ crop: Raster, _ mask: Plane) throws -> [Float] {
        let patches = try MLMultiArray(shape: [1, 256], dataType: .float32)
        for p in 0..<256 {
            var s: Float = 0
            for y in 0..<14 { for x in 0..<14 { s += mask[p % 16 * 14 + x, p / 16 * 14 + y] } }
            patches[p] = NSNumber(value: s / 196 > 0.5 ? s / 196 : 0)
        }
        let out = try models.instance.prediction(from: MLDictionaryFeatureProvider(dictionary: ["image": crop.pixelBuffer(), "patchMask": patches]))
        guard let v = try out.featureValue(for: "embedding")?.multiArrayValue?.floats(), v.count == 768 else { throw VisionError.modelOutput("instance embedding") }
        return v
    }

    /// Drops only clear mistakes: a stricter limit also threw away real vests and tank tops.
    /// Skin, hair, bags and instruments are not clothes, however neat their outline.
    func isClothing(_ d: GarmentDescriptor, slot: GarmentSlot) -> Bool {
        func best(_ s: String) -> Float { models.taxonomy.categories.filter { $0.slot == s }.map { GarmentMatcher.dot($0.vector, d.semantics) }.max() ?? 0 }
        return (best(slot.family) - best("reject")) * models.taxonomy.logitScale > -2
    }

    func classify(_ v: [Float], slot: GarmentSlot) -> [CategoryGuess] {
        let list = models.taxonomy.categories.filter { $0.slot == slot.family }
        let logits = list.map { GarmentMatcher.dot($0.vector, v) * models.taxonomy.logitScale }
        let top = logits.max() ?? 0, e = logits.map { exp($0 - top) }, sum = e.reduce(0, +)
        return zip(list, e).map { CategoryGuess(name: $0.name, confidence: $1 / sum) }.sorted { $0.confidence > $1.confidence }.prefix(3).map { $0 }
    }

    /// 8 lightness bins plus an 8x8 hue-plane grid, soft-assigned; and the median colour.
    static func colour(_ crop: Raster, _ mask: Plane) -> ([Float], LabColor) {
        var light = [Float](repeating: 0, count: 8), chroma = [Float](repeating: 0, count: 64), labs: [LabColor] = []
        for i in mask.v.indices where mask.v[i] > 0.9 {
            let c = LabColor(r: crop.pixels[i * 4], g: crop.pixels[i * 4 + 1], b: crop.pixels[i * 4 + 2])
            labs.append(c)
            let l = min(6.999, max(0, c.l / 100 * 7)), l0 = Int(l); light[l0] += 1 - (l - Float(l0)); light[l0 + 1] += l - Float(l0)
            let u = min(6.999, max(0, (c.a + 56) / 16)), w = min(6.999, max(0, (c.b + 56) / 16)), u0 = Int(u), w0 = Int(w), fu = u - Float(u0), fw = w - Float(w0)
            chroma[w0 * 8 + u0] += (1 - fu) * (1 - fw); chroma[w0 * 8 + u0 + 1] += fu * (1 - fw)
            chroma[(w0 + 1) * 8 + u0] += (1 - fu) * fw; chroma[(w0 + 1) * 8 + u0 + 1] += fu * fw
        }
        guard !labs.isEmpty else { return (light + chroma, LabColor(l: 0, a: 0, b: 0)) }
        let n = Float(labs.count)
        func median(_ k: KeyPath<LabColor, Float>) -> Float { let s = labs.map { $0[keyPath: k] }.sorted(); return s[s.count / 2] }
        return ((light + chroma).map { $0 / n }, LabColor(l: median(\.l), a: median(\.a), b: median(\.b)))
    }
}
