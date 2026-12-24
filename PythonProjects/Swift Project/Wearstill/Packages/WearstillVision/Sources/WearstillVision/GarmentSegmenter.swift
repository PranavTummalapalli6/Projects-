import CoreGraphics
import CoreML
import Foundation

/// Cuts garments out of a photo of one person: Vision finds the body, body landmarks become
/// point prompts, and SAM 2.1 turns each set of prompts into a garment mask.
struct GarmentSegmenter {
    let models: VisionModels

    struct Encoding { let image, s0, s1: MLFeatureValue; let width, height: Int }
    struct Candidate { var logits: Plane; var score: Float }

    func encode(_ image: Raster, _ cg: CGImage) throws -> Encoding {
        let input = try Raster(cg, width: 1024, height: 1024).pixelBuffer()
        let out = try models.samEncoder.prediction(from: MLDictionaryFeatureProvider(dictionary: ["image": input]))
        guard let e = out.featureValue(for: "image_embedding"), let s0 = out.featureValue(for: "feats_s0"), let s1 = out.featureValue(for: "feats_s1")
        else { throw VisionError.modelOutput("SAM encoder") }
        return Encoding(image: e, s0: s0, s1: s1, width: image.width, height: image.height)
    }

    /// Three candidate masks as 256 px logits.
    func decode(_ e: Encoding, positive: [CGPoint], negative: [CGPoint]) throws -> [Candidate] {
        let all = positive.map { ($0, 1) } + negative.map { ($0, 0) }
        let points = try MLMultiArray(shape: [1, NSNumber(value: all.count), 2], dataType: .float32)
        let labels = try MLMultiArray(shape: [1, NSNumber(value: all.count)], dataType: .float32)
        for (i, (p, l)) in all.enumerated() {
            points[[0, NSNumber(value: i), 0]] = NSNumber(value: Float(p.x) / Float(e.width) * 1024)
            points[[0, NSNumber(value: i), 1]] = NSNumber(value: Float(p.y) / Float(e.height) * 1024)
            labels[[0, NSNumber(value: i)]] = NSNumber(value: l)
        }
        let prompt = try models.samPrompt.prediction(from: MLDictionaryFeatureProvider(dictionary: ["points": points, "labels": labels]))
        let out = try models.samDecoder.prediction(from: MLDictionaryFeatureProvider(dictionary: [
            "image_embedding": e.image, "feats_s0": e.s0, "feats_s1": e.s1,
            "sparse_embedding": prompt.featureValue(for: "sparse_embeddings")!, "dense_embedding": prompt.featureValue(for: "dense_embeddings")!]))
        guard let m = try out.featureValue(for: "low_res_masks")?.multiArrayValue?.floats(),
              let s = try out.featureValue(for: "scores")?.multiArrayValue?.floats(), m.count == 3 * 65536, s.count == 3
        else { throw VisionError.modelOutput("SAM decoder") }
        return (0..<3).map { Candidate(logits: Plane(width: 256, height: 256, values: Array(m[$0 * 65536..<($0 + 1) * 65536])), score: s[$0]) }
    }

    // MARK: Choosing masks

    /// A candidate mask judged against the body, at 256 px.
    private struct Judged {
        var logits: Plane
        var on: [Bool]
        var count: Int
        var color: LabColor
        var isSkin: Bool
        var inside: Float
        var sam: Float
        func share(of region: [Bool]) -> Float {
            var hit = 0, all = 0
            for i in region.indices where region[i] { all += 1; if on[i] { hit += 1 } }
            return all > 0 ? Float(hit) / Float(all) : 0
        }
        func portion(in region: [Bool]) -> Float {
            var hit = 0
            for i in region.indices where region[i] && on[i] { hit += 1 }
            return Float(hit) / Float(max(1, count))
        }
        func overlap(_ o: Judged) -> Float { portion(in: o.on) }
    }

    /// Small colour view of the photo, for telling skin from cloth and joining same-coloured parts.
    private struct Palette {
        let lab: [LabColor]
        let skin: LabColor?
        init(_ cg: CGImage, face: CGPoint?, radius: CGFloat) {
            let r = Raster(cg, width: 256, height: 256)
            lab = (0..<65536).map { LabColor(r: r.pixels[$0 * 4], g: r.pixels[$0 * 4 + 1], b: r.pixels[$0 * 4 + 2]) }
            if let f = face {
                let k = max(2, Int(radius)); var px: [LabColor] = []
                for dy in -k...k { for dx in -k...k where dx * dx + dy * dy <= k * k {
                    let x = Int(f.x) + dx, y = Int(f.y) + dy
                    if x >= 0, y >= 0, x < 256, y < 256 { px.append(lab[y * 256 + x]) }
                } }
                skin = Palette.median(px)
            } else { skin = nil }
        }
        static func median(_ v: [LabColor]) -> LabColor? {
            guard !v.isEmpty else { return nil }
            func m(_ k: KeyPath<LabColor, Float>) -> Float { v.map { $0[keyPath: k] }.sorted()[v.count / 2] }
            return LabColor(l: m(\.l), a: m(\.a), b: m(\.b))
        }
        func isSkin(_ c: LabColor) -> Bool {
            guard let s = skin, hypot(s.a, s.b) > 8, s.a > 2 else { return false }
            return hypot(c.a - s.a, c.b - s.b) < 9 && abs(c.l - s.l) < 24
        }
        /// Looser, for parts being added to a garment: tattooed or shaded arms are still arms.
        func isSkinTone(_ c: LabColor) -> Bool {
            guard let s = skin, hypot(s.a, s.b) > 8, s.a > 2 else { return false }
            return hypot(c.a - s.a, c.b - s.b) < 14 && c.a > 4 && c.b > 4 && abs(c.l - s.l) < 34
        }
    }

    private func region(_ size: CGSize, _ inside: (CGPoint) -> Bool) -> [Bool] {
        (0..<65536).map { inside(CGPoint(x: (CGFloat($0 % 256) + 0.5) / 256 * size.width, y: (CGFloat($0 / 256) + 0.5) / 256 * size.height)) }
    }

    static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let d = CGPoint(x: b.x - a.x, y: b.y - a.y), l = d.x * d.x + d.y * d.y
        let t = l > 0 ? max(0, min(1, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / l)) : 0
        return p.distance(to: CGPoint(x: a.x + d.x * t, y: a.y + d.y * t))
    }

    static func inQuad(_ p: CGPoint, _ q: [CGPoint]) -> Bool {
        var sign: CGFloat = 0
        for i in q.indices {
            let a = q[i], b = q[(i + 1) % q.count], c = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
            if c != 0 { if sign * c < 0 { return false }; sign = c }
        }
        return true
    }

    func segment(image: Raster, cg: CGImage, pose original: Pose, person personMask: Plane) throws -> [DetectedGarment] {
        let size = CGSize(width: image.width, height: image.height)
        let person = personMask.resized(width: 256, height: 256)
        let encoding = try encode(image, cg)
        let frame = CGRect(origin: .zero, size: size)

        // A photo cropped at the waist still shows a top: place the hips where they would be.
        var pose = original
        if pose[.shoulderA] != nil, pose[.shoulderB] != nil, !pose.hasHips {
            let a = pose[.shoulderA]!, b = pose[.shoulderB]!, drop = max(a.distance(to: b) * 1.3, size.width * 0.15)
            pose.points[.hipA] = CGPoint(x: lerp(a, b, 0.18).x, y: a.y + drop); pose.points[.hipB] = CGPoint(x: lerp(a, b, 0.82).x, y: b.y + drop)
        }
        let unit = pose.torsoLength ?? size.height / 4
        let palette = Palette(cg, face: pose[.nose].map { CGPoint(x: $0.x * 256 / size.width, y: $0.y * 256 / size.height) }, radius: unit * 0.07 * 256 / size.width)
        let face = pose[.nose].map { [$0] } ?? []
        let hands = [Joint.wristA, .wristB].compactMap { pose[$0] }
        // Points no garment may cover: the head (also seen from behind) and the shoes.
        var never = face
        if let a = pose[.shoulderA], let b = pose[.shoulderB] { never.append(CGPoint(x: mid(a, b).x, y: mid(a, b).y - unit * 0.5)) }
        for (k, a) in [(Joint.kneeA, Joint.ankleA), (.kneeB, .ankleB)] { if let k = pose[k], let a = pose[a] { never.append(lerp(k, a, 1.2)) } }
        let bodyScale = size.width * size.height / 65536

        func pool(_ prompts: [([CGPoint], [CGPoint])]) throws -> [Judged] {
            var out: [Judged] = []
            for (positive, negative) in prompts {
                let pos = positive.filter(frame.contains), neg = negative.filter(frame.contains)
                guard !pos.isEmpty else { continue }
                for c in try decode(encoding, positive: pos, negative: neg) {
                    let on = c.logits.v.map { $0 > 0 }
                    let idx = on.indices.filter { on[$0] }
                    guard CGFloat(idx.count) * bodyScale > 0.05 * unit * unit else { continue }
                    let inside = Float(idx.filter { person.v[$0] > 0.4 }.count) / Float(idx.count)
                    let color = Palette.median(stride(from: 0, to: idx.count, by: max(1, idx.count / 500)).map { palette.lab[idx[$0]] })!
                    if never.filter({ hit(on, $0, size) }).count > (never.count > 3 ? 1 : 0) { continue }
                    let j = Judged(logits: c.logits, on: on, count: idx.count, color: color, isSkin: palette.isSkin(color), inside: inside, sam: c.score)
                    if inside > 0.6, !out.contains(where: { $0.count == j.count }) { out.append(j) }
                }
            }
            return out
        }

        /// Adds other parts of the same garment: the second panel of an open jacket, a sleeve, the other leg.
        func extended(_ main: Judged, from pool: [Judged], avoiding other: Judged?, blocked: [Bool]) -> Plane {
            var logits = main.logits, on = main.on
            for c in pool.sorted(by: { $0.sam > $1.sam }) where c.sam > 0.55 && !c.isSkin && !palette.isSkinTone(c.color) && c.color.distance(to: main.color) < 15 && c.inside > 0.8 {
                if c.portion(in: blocked) > 0.3 { continue }
                if let o = other, c.overlap(o) > 0.1 { continue }
                var new = 0
                for i in on.indices where c.on[i] && !on[i] { new += 1 }
                guard new * 20 > main.count, c.count < main.count * 2 else { continue }
                for i in on.indices where c.on[i] { on[i] = true; logits.v[i] = max(logits.v[i], c.logits.v[i]) }
            }
            return logits
        }

        var found: [(GarmentSlot, Plane, Float)] = []
        let none = [Bool](repeating: false, count: 65536)
        var legs = none, thighs = none, chestArea = none
        if pose.hasLegs {
            let hA = pose[.hipA]!, hB = pose[.hipB]!
            let kA = pose[.kneeA] ?? CGPoint(x: hA.x, y: pose[.kneeB]!.y), kB = pose[.kneeB] ?? CGPoint(x: hB.x, y: pose[.kneeA]!.y)
            thighs = region(size) { p in Self.distance(p, lerp(hA, kA, 0.12), lerp(hA, kA, 0.62)) < unit * 0.13 || Self.distance(p, lerp(hB, kB, 0.12), lerp(hB, kB, 0.62)) < unit * 0.13 }
            legs = region(size) { p in Self.distance(p, lerp(hA, kA, 0.45), kA) < unit * 0.16 || Self.distance(p, lerp(hB, kB, 0.45), kB) < unit * 0.16 }
        }

        if pose.hasTorso {
            let sA = pose[.shoulderA]!, sB = pose[.shoulderB]!, hA = pose[.hipA]!, hB = pose[.hipB]!
            func torso(_ u: CGFloat, _ v: CGFloat) -> CGPoint { lerp(lerp(sA, hA, v), lerp(sB, hB, v), u) }
            let quad = [torso(0.02, 0.06), torso(0.98, 0.06), torso(0.98, 0.85), torso(0.02, 0.85)]
            // Hands and forearms in front of the chest are not missing cloth.
            let arms = [(Joint.elbowA, Joint.wristA), (.elbowB, .wristB)].compactMap { e, w in pose[e].flatMap { e in pose[w].map { (e, $0) } } }
            let chest = region(size) { p in frame.contains(p) && Self.inQuad(p, quad) && !arms.contains { Self.distance(p, $0.0, $0.1) < unit * 0.1 } }
            chestArea = region(size) { Self.inQuad($0, [torso(0.05, 0.05), torso(0.95, 0.05), torso(0.95, 0.8), torso(0.05, 0.8)]) }
            let left = torso(0.1, 0.35), right = torso(0.9, 0.35), centre = torso(0.5, 0.35)
            let down = legs == none ? [] : [lerp(hA, pose[.kneeA] ?? hA, 0.6), lerp(hB, pose[.kneeB] ?? hB, 0.6)]
            let clear = hands.filter { !Self.inQuad($0, quad) }
            let away = face + down + clear
            let sleeves = [(sA, Joint.elbowA, Joint.wristA), (sB, .elbowB, .wristB)].flatMap { s, e, w -> [CGPoint] in
                guard let e = pose[e] else { return [] }
                return [lerp(s, e, 0.6)] + (pose[w].map { [lerp(e, $0, 0.4)] } ?? [])
            }
            let below = zip(legs, thighs).map { $0 || $1 }
            let candidates = try pool([([left, right], away), ([left, right, centre], away), ([centre], face + down + [left, right]), ([left], away), ([right], away),
                                       ([torso(0.25, 0.6), torso(0.75, 0.6)], away), ([torso(0.5, 0.75)], away), ([torso(0.5, 0.12), torso(0.5, 0.6)], away)])
            func score(_ j: Judged) -> Float {
                let limbs = j.portion(in: legs)
                return j.sam + 1.3 * j.share(of: chest) + 0.5 * j.inside - (j.isSkin ? 0.9 : 0) - 0.8 * limbs - face.reduce(0) { $0 + (hit(j, $1, size) ? 0.8 : 0) }
            }
            if let main = candidates.max(by: { score($0) < score($1) }), main.share(of: chest) > 0.18 {
                // An open layer over an inner top: two clean, differently coloured masks that share the chest.
                // The inner one must run from the neckline down, which a printed logo does not.
                let clean = candidates.filter { !$0.isSkin && $0.sam > 0.6 && $0.portion(in: legs) < 0.25 && $0.share(of: chest) > 0.1 }
                let sides = [left, right, torso(0.04, 0.2), torso(0.96, 0.2), torso(0.04, 0.6), torso(0.96, 0.6)]
                func outward(_ j: Judged) -> Int { sides.filter { hit(j, $0, size) }.count }
                func column(_ j: Judged) -> Bool {
                    let rows = [0.18, 0.3, 0.42, 0.54, 0.66].filter { v in [0.35, 0.5, 0.65].contains { hit(j, torso($0, v), size) } }
                    return rows.count >= 4 && rows.first == 0.18
                }
                var pair: (outer: Judged, inner: Judged, value: Float)?
                for inner in clean where column(inner) && outward(inner) <= 2 {
                    for outer in clean where outward(outer) > outward(inner) && outer.color.distance(to: inner.color) > 9 && inner.overlap(outer) < 0.15 && outer.overlap(inner) < 0.15 && outer.count * 2 > inner.count {
                        let v = outer.share(of: chest) + inner.share(of: chest) + 0.25 * (outer.sam + inner.sam) + 0.05 * Float(outward(outer))
                        if v > pair?.value ?? 0 { pair = (outer, inner, v) }
                    }
                }
                let extra = try pool(sleeves.map { ([$0], face) })
                if let (outer, inner, _) = pair, outer.share(of: chest) + inner.share(of: chest) > main.share(of: chest) - 0.15 {
                    found.append((.outer, extended(outer, from: candidates + extra, avoiding: inner, blocked: below), outer.sam))
                    found.append((.upper, inner.logits, inner.sam))
                } else {
                    found.append((.upper, extended(main, from: candidates + extra, avoiding: nil, blocked: below), main.sam))
                }
            }
        }

        if pose.hasLegs {
            let hA = pose[.hipA]!, hB = pose[.hipB]!, kA = pose[.kneeA], kB = pose[.kneeB]
            let pairs = [(hA, kA), (hB, kB)].compactMap { h, k in k.map { (h, $0) } }
            var away = face
            if pose.hasTorso { away.append(lerp(mid(pose[.shoulderA]!, pose[.shoulderB]!), mid(hA, hB), 0.45)) }
            // Just past the ankle is the shoe.
            for (k, a) in [(Joint.kneeA, Joint.ankleA), (.kneeB, .ankleB)] {
                if let k = pose[k], let a = pose[a] { away.append(lerp(k, a, 1.22)) }
            }
            var prompts = [(pairs.map { lerp($0, $1, 0.4) }, away), (pairs.map { lerp($0, $1, 0.2) }, away),
                           (pairs.map { lerp($0, $1, 0.25) } + pairs.map { lerp($0, $1, 0.95) }, away)]
            prompts += pairs.map { ([lerp($0, $1, 0.4)], away) }
            let candidates = try pool(prompts)
            func score(_ j: Judged) -> Float {
                let chestHit = pose.hasTorso && hit(j, away[min(face.count, away.count - 1)], size)
                return j.sam + 1.3 * j.share(of: thighs) + 0.3 * j.share(of: legs) + 0.5 * j.inside - (j.isSkin ? 1.2 : 0) - (chestHit ? 0.4 : 0) - 1.2 * j.share(of: chestArea)
            }
            if let main = candidates.max(by: { score($0) < score($1) }), !main.isSkin, main.share(of: thighs) > 0.2 {
                found.append((.lower, extended(main, from: candidates, avoiding: nil, blocked: chestArea), main.sam))
            }
        }

        // A dress answers both prompts with the same region.
        if let u = found.firstIndex(where: { $0.0 == .upper }), let l = found.firstIndex(where: { $0.0 == .lower }) {
            let a = binary(found[u].1), b = binary(found[l].1)
            if Plane.iou(a, b) > 0.55 { found[u].0 = .full; found.remove(at: l) }
        }

        // Where two pieces claim a pixel, the more certain one keeps it.
        var logits = found.map { Self.fillingHoles($0.1) }
        for i in logits.indices { for j in logits.indices where j > i {
            for k in 0..<65536 where logits[i].v[k] > 0 && logits[j].v[k] > 0 {
                // Subtracting keeps the shared edge smooth instead of stair-stepped.
                let a = logits[i].v[k], b = logits[j].v[k]
                logits[i].v[k] = a - b; logits[j].v[k] = b - a
            }
        } }

        let personFull = personMask.resized(width: image.width, height: image.height).blurred(radius: max(2, image.width / 120))
        return found.indices.compactMap { i -> DetectedGarment? in
            var m = logits[i].blurred(radius: 1).resized(width: image.width, height: image.height)
            for k in m.v.indices {
                // A tight, soft edge: starts slightly inside the outline so no background halo survives.
                let t = max(0, min(1, (m.v[k] - 0.2) / 2.2))
                m.v[k] = personFull.v[k] > 0.12 ? t * t * (3 - 2 * t) : 0
            }
            m = m.keepingLargeComponents()
            guard let b = m.bounds(), m.area > 0.004 * Float(m.v.count) else { return nil }
            let edge: CGFloat = 3
            let cut = b.minX < edge || b.maxX > size.width - edge || b.maxY > size.height - edge
            return DetectedGarment(id: UUID(), slot: found[i].0, mask: m, bounds: b, segmentationScore: found[i].2, isPartial: cut)
        }
    }

    private func hit(_ j: Judged, _ p: CGPoint, _ size: CGSize) -> Bool { hit(j.on, p, size) }
    private func hit(_ on: [Bool], _ p: CGPoint, _ size: CGSize) -> Bool {
        let x = Int(p.x * 256 / size.width), y = Int(p.y * 256 / size.height)
        return x >= 0 && y >= 0 && x < 256 && y < 256 && on[y * 256 + x]
    }

    /// Prints and logos sometimes come back as holes. Fills enclosed gaps up to a tenth of the piece.
    static func fillingHoles(_ l: Plane) -> Plane {
        var out = l, seen = l.v.map { $0 > 0 }, stack: [Int] = []
        let area = seen.reduce(0) { $0 + ($1 ? 1 : 0) }, w = l.width, h = l.height
        for start in seen.indices where !seen[start] {
            var hole: [Int] = [], touchesEdge = false
            stack.append(start); seen[start] = true
            while let i = stack.popLast() {
                hole.append(i)
                let x = i % w, y = i / w
                if x == 0 || y == 0 || x == w - 1 || y == h - 1 { touchesEdge = true }
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < w && ny < h && !seen[ny * w + nx] {
                    seen[ny * w + nx] = true; stack.append(ny * w + nx)
                }
            }
            if !touchesEdge, hole.count * 10 < area { for i in hole { out.v[i] = max(3, out.v[i]) } }
        }
        return out
    }

    private func binary(_ l: Plane) -> Plane { Plane(width: l.width, height: l.height, values: l.v.map { $0 > 0 ? 1 : 0 }) }
}
