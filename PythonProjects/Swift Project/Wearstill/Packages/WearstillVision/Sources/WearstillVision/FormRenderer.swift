import CoreGraphics
import Foundation

public struct FormRender: Sendable {
    public struct Piece: Sendable, Identifiable {
        public let id: UUID
        public let slot: GarmentSlot
        /// Transparent, same size as the mannequin canvas.
        public let image: CGImage
        public let bounds: CGRect
        public init(id: UUID, slot: GarmentSlot, image: CGImage, bounds: CGRect) { self.id = id; self.slot = slot; self.image = image; self.bounds = bounds }
    }
    public let mannequin: CGImage
    /// Back to front.
    public let pieces: [Piece]
    /// 0 for the bare figure, otherwise 1 + index into `pieces` of the topmost cloth.
    let labels: [UInt8]
    public let notes: [String]
    /// Whether body-fitted rendering was good enough to stand on its own.
    public let isFaithful: Bool

    init(mannequin: CGImage, pieces: [Piece], labels: [UInt8], notes: [String], isFaithful: Bool) {
        self.mannequin = mannequin; self.pieces = pieces; self.labels = labels; self.notes = notes; self.isFaithful = isFaithful
    }

    /// Rebuilds a saved render; tap regions come back from the cloth's own transparency.
    public init(mannequin: CGImage, pieces: [Piece], notes: [String], isFaithful: Bool) {
        var labels = [UInt8](repeating: 0, count: Mannequin.width * Mannequin.height)
        for (n, p) in pieces.enumerated() {
            let r = Raster(p.image, width: Mannequin.width, height: Mannequin.height)
            // Contact shadows are black and at most 42% opaque; cloth is above that.
            for i in labels.indices where r.pixels[i * 4 + 3] > 115 { labels[i] = UInt8(n + 1) }
        }
        self.init(mannequin: mannequin, pieces: pieces, labels: labels, notes: notes, isFaithful: isFaithful)
    }

    /// The bare figure, for days without an outfit.
    public static func empty(_ style: MannequinStyle) -> FormRender {
        FormRender(mannequin: Mannequin.style(style).image.cgImage, pieces: [], labels: [UInt8](repeating: 0, count: Mannequin.width * Mannequin.height), notes: [], isFaithful: true)
    }

    /// The piece under a tap in canvas pixels, forgiving by about a fingertip.
    public func piece(at p: CGPoint, slop: Int = 26) -> Piece? {
        let w = Mannequin.width, h = Mannequin.height
        func at(_ x: Int, _ y: Int) -> Piece? {
            guard x >= 0, y >= 0, x < w, y < h, case let l = Int(labels[y * w + x]), l > 0 else { return nil }
            return pieces[l - 1]
        }
        if let hit = at(Int(p.x), Int(p.y)) { return hit }
        for r in stride(from: 4, through: slop, by: 4) { for k in 0..<16 {
            let t = Double(k) / 16 * 2 * .pi
            if let hit = at(Int(p.x) + Int(Double(r) * cos(t)), Int(p.y) + Int(Double(r) * sin(t))) { return hit }
        } }
        return nil
    }

    public var composite: CGImage {
        let c = CGContext(data: nil, width: Mannequin.width, height: Mannequin.height, bitsPerComponent: 8, bytesPerRow: 0, space: Raster.space, bitmapInfo: Raster.info)!
        let r = CGRect(x: 0, y: 0, width: Mannequin.width, height: Mannequin.height)
        c.draw(mannequin, in: r); for p in pieces { c.draw(p.image, in: r) }
        return c.makeImage()!
    }
}

/// Dresses The Form in the photographed cloth. The photo is bent bone by bone from the wearer's
/// pose into the mannequin's, with one shared warp for the whole outfit so hems and waistbands
/// still meet. Only photographed pixels are ever shown: what the camera could not see stays bare.
public enum FormRenderer {
    /// Maps canvas points near one bone back to photo points.
    private struct Bone {
        enum Part { case torso, armA, armB, legA, legB }
        let part: Part
        let ta, tb: SIMD2<Float>   // on the mannequin
        let sa, sb: SIMD2<Float>   // in the photo
        let across: Float          // photo pixels per canvas pixel, across the limb
        let radius: Float
        func source(_ p: SIMD2<Float>) -> SIMD2<Float> {
            let d = tb - ta, len = (d * d).sum().squareRoot(), u = d / len, v = SIMD2(-u.y, u.x)
            let q = p - ta, along = (q * u).sum(), side = (q * v).sum()
            let e = sb - sa, el = max(1, (e * e).sum().squareRoot()), us = e / el, vs = SIMD2(-us.y, us.x)
            // Past either end keep the natural scale rather than the bone's stretch.
            let inner = max(0, min(len, along)), outer = along - inner
            return sa + us * (inner * el / len + outer * across) + vs * (side * across)
        }
        func distance(_ p: SIMD2<Float>) -> Float { segment(p, ta, tb) }
        func photoDistance(_ p: SIMD2<Float>) -> Float { segment(p, sa, sb) }
    }

    private static func segment(_ p: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
        let d = b - a, l = (d * d).sum(), t = l > 0 ? max(0, min(1, ((p - a) * d).sum() / l)) : 0, q = p - a - d * t
        return (q * q).sum().squareRoot()
    }

    public static func render(_ a: OutfitAnalysis, style: MannequinStyle) -> FormRender {
        let form = a.pose.hasTorso ? Mannequin.posed(style, like: a.pose) : Mannequin.style(style), J = form.joints, pose = a.pose
        func t(_ j: Joint) -> SIMD2<Float> { SIMD2(Float(J[j]!.x), Float(J[j]!.y)) }
        func s(_ j: Joint) -> SIMD2<Float>? { pose[j].map { SIMD2(Float($0.x), Float($0.y)) } }
        var notes: [String] = []
        guard let sA = s(.shoulderA), let sB = s(.shoulderB), let hA = s(.hipA), let hB = s(.hipB) else {
            return FormRender(mannequin: form.image.cgImage, pieces: [], labels: [UInt8](repeating: 0, count: Mannequin.width * Mannequin.height),
                              notes: ["Your shoulders and hips need to be visible to dress The Form."], isFaithful: false)
        }
        func len(_ v: SIMD2<Float>) -> Float { (v * v).sum().squareRoot() }
        let tS = (t(.shoulderA) + t(.shoulderB)) / 2, tH = (t(.hipA) + t(.hipB)) / 2, sS = (sA + sB) / 2, sH = (hA + hB) / 2
        let byLength = len(sH - sS) / len(tH - tS), byWidth = len(sB - sA) / len(t(.shoulderB) - t(.shoulderA))
        // Photo pixels per canvas pixel. A turned body looks narrow, so width counts only as far as it is plausible.
        let unit = 0.55 * byLength + 0.45 * max(byLength * 0.72, min(byLength * 1.35, byWidth))
        let turned = byWidth < byLength * 0.6
        if turned { notes.append("You were turned sideways, so The Form shows one side of the outfit.") }

        // Clothes slimmer than the figure are eased out to fit, the way a stylist pins them.
        let cloth = a.garments.map(\.mask), size = SIMD2(Float(a.raster.width), Float(a.raster.height)), R = Mannequin.radii(style)
        func halfWidth(_ c: SIMD2<Float>, _ dir: SIMD2<Float>, limit: Float) -> Float? {
            func inside(_ p: SIMD2<Float>) -> Bool {
                p.x >= 0 && p.y >= 0 && p.x < size.x && p.y < size.y && cloth.contains { $0[Int(p.x), Int(p.y)] > 0.5 }
            }
            guard inside(c) else { return nil }
            var ends: [Float] = []
            for s in [Float(-1), 1] { var r: Float = 0; while r < limit, inside(c + dir * (s * r)) { r += 2 }; ends.append(r) }
            return min(ends[0], ends[1]) * 0.6 + max(ends[0], ends[1]) * 0.4
        }
        func ease(_ measured: [Float], _ figure: Float, _ natural: Float) -> Float {
            guard !measured.isEmpty else { return natural }
            let m = measured.sorted()[measured.count / 2]
            return max(natural * 0.62, min(natural, m / (figure * 1.05)))
        }

        var bones: [Bone] = []
        func limb(_ part: Bone.Part, _ a: Joint, _ b: Joint, _ radius: Float, _ figure: Float) -> Bool {
            guard let p = s(a), let q = s(b) else { return false }
            let natural = len(t(b) - t(a)) * unit, actual = len(q - p)
            guard actual > natural * 0.22 else { return false }
            // A limb pointing at the camera is short; do not stretch it into mush.
            let far = p + (q - p) / actual * max(actual, natural * 0.5)
            let u = (q - p) / actual, side = SIMD2(-u.y, u.x)
            let m = [Float(0.35), 0.5, 0.65, 0.8].compactMap { halfWidth(p + (q - p) * $0, side, limit: radius * 2.4 * unit) }
            bones.append(Bone(part: part, ta: t(a), tb: t(b), sa: p, sb: far, across: ease(m, figure, unit), radius: radius)); return true
        }
        let armA = limb(.armA, .shoulderA, .elbowA, 48, R.arm * 0.9), armB = limb(.armB, .shoulderB, .elbowB, 48, R.arm * 0.9)
        let foreA = armA && limb(.armA, .elbowA, .wristA, 36, R.arm * 0.62), foreB = armB && limb(.armB, .elbowB, .wristB, 36, R.arm * 0.62)
        let legA = limb(.legA, .hipA, .kneeA, 70, (R.thigh + R.knee) / 2), legB = limb(.legB, .hipB, .kneeB, 70, (R.thigh + R.knee) / 2)
        if legA { _ = limb(.legA, .kneeA, .ankleA, 48, (R.knee + R.ankle) / 2) }
        if legB { _ = limb(.legB, .kneeB, .ankleB, 48, (R.knee + R.ankle) / 2) }

        // Torso: a smooth map between the two shoulder-hip quadrilaterals, measured from the centre line.
        let tdS = (t(.shoulderB) - t(.shoulderA)) / 2, tdH = (t(.hipB) - t(.hipA)) / 2
        func half(_ v: SIMD2<Float>, _ natural: Float) -> SIMD2<Float> {
            let l = max(1, len(v)), want = natural * unit; return v / l * (0.5 * l + 0.5 * want)
        }
        var sdS = half((sB - sA) / 2, len(tdS)), sdH = half((hB - hA) / 2, len(tdH))
        for (level, figure) in [(Float(0.3), R.chest), (1.02, R.seat)] {
            let v = level < 0.5 ? sdS : sdH, td = level < 0.5 ? len(tdS) : len(tdH), dir = v / len(v)
            let m = [Float(-0.06), 0, 0.06].compactMap { halfWidth(sS + (sH - sS) * (level + $0), dir, limit: figure * 2.2 * unit) }
            let natural = len(v) / td, k = ease(m, figure, natural) / natural
            if level < 0.5 { sdS *= max(k, 0.8) } else { sdH *= k }
        }
        func torso(_ p: SIMD2<Float>) -> SIMD2<Float> {
            let v = (p.y - tS.y) / (tH.y - tS.y), k = max(0, min(1, v))
            let tw = len(tdS) * (1 - k) + len(tdH) * k
            let side = (p.x - tS.x) / tw
            let axis = sH - sS
            return sS + axis * k + axis / len(axis) * ((v - k) * (tH.y - tS.y) * unit) + (sdS * (1 - k) + sdH * k) * side
        }
        func torsoDistance(_ p: SIMD2<Float>) -> Float {
            let k = max(0, min(1, (p.y - tS.y) / (tH.y - tS.y)))
            let w = len(tdS) * 0.62 * (1 - k) + len(tdH) * 0.95 * k
            let dx = max(0, abs(p.x - tS.x) - w), dy = max(0, tS.y - 30 - p.y) + max(0, p.y - tH.y - 10)
            return (dx * dx + dy * dy).squareRoot()
        }
        // The same measure in the photo, to tell which body part a photo pixel belongs to.
        func photoTorso(_ p: SIMD2<Float>) -> Float {
            let ax = sH - sS, l = len(ax), u = ax / l, q = p - sS, v = (q * u).sum() / l, k = max(0, min(1, v))
            let c = sS + ax * k, half = len(sdS) * 0.95 * (1 - k) + len(sdH) * 1.45 * k
            let r = p - c, side = abs((r * SIMD2(-u.y, u.x)).sum()), along = abs(v - k) * l
            let dx = max(0, side - half)
            return (dx * dx + along * along).squareRoot() / unit
        }

        let W = Mannequin.width, H = Mannequin.height, order = a.garments.sorted { $0.slot.layer < $1.slot.layer }
        let skirt = order.first { $0.slot == .lower || $0.slot == .full }.map(isSkirt) ?? false
        var map = [SIMD2<Float>](repeating: SIMD2(-1, -1), count: W * H), trust = [Float](repeating: 0, count: W * H), legArea = [Bool](repeating: false, count: W * H)
        var skirtMap = [SIMD2<Float>](), hasArmBones = !bones.isEmpty
        if skirt { skirtMap = [SIMD2<Float>](repeating: SIMD2(-1, -1), count: W * H) }
        hasArmBones = armA || armB
        let kneeT = (t(.kneeA) + t(.kneeB)) / 2
        let kneeS: SIMD2<Float> = { if let a = s(.kneeA), let b = s(.kneeB) { return (a + b) / 2 }; return sH + (sH - sS) / len(sH - sS) * len(kneeT - tH) * unit }()

        map.withUnsafeMutableBufferPointer { mp in trust.withUnsafeMutableBufferPointer { tp in legArea.withUnsafeMutableBufferPointer { lp in skirtMap.withUnsafeMutableBufferPointer { kp in
            nonisolated(unsafe) let mp = mp, tp = tp, kp = kp, lp = lp
            let bones = bones
            DispatchQueue.concurrentPerform(iterations: H) { y in
                for x in 0..<W {
                    let p = SIMD2(Float(x) + 0.5, Float(y) + 0.5)
                    if p.y < 120 { continue }
                    // Weights fall off fast, so each limb is nearly rigid and joints bend smoothly.
                    func weight(_ d: Float) -> Float { let q = 1 / (d + 9); return q * q * q * q }
                    let dT = torsoDistance(p)
                    var sum = torso(p) * weight(dT), total = weight(dT), best = dT, part = Bone.Part.torso
                    for b in bones {
                        let raw = b.distance(p), d = max(0, raw - b.radius * 0.35), w = weight(d)
                        sum += b.source(p) * w; total += w
                        if d < best { best = d; part = b.part }
                    }
                    let src = sum / total
                    mp[y * W + x] = src

                    // Does the photo pixel belong to the same part of the body? Stops a hanging arm
                    // from being painted a second time as a wider torso, and one leg as part of the other.
                    var own = part == .torso ? photoTorso(src) : Float.infinity, other = part == .torso ? Float.infinity : photoTorso(src)
                    for b in bones {
                        let d = max(0, b.photoDistance(src) / unit - b.radius * (b.part == .legA || b.part == .legB ? 0.5 : 0.75))
                        if b.part == part { own = min(own, d) } else { other = min(other, d) }
                    }
                    let isLeg = part == .legA || part == .legB
                    lp[y * W + x] = isLeg
                    let lead = own - other
                    tp[y * W + x] = own < 6 ? 1 : max(0, min(1, 1 - (lead - (isLeg ? 10 : 8)) / 14))
                    if skirt {
                        if p.y < tH.y { kp[y * W + x] = torso(p) } else {
                            let axis = kneeS - sH, k = (p.y - tH.y) / (kneeT.y - tH.y)
                            kp[y * W + x] = sH + axis * k + sdH / max(1, len(sdH)) * ((p.x - tH.x) * unit)
                        }
                    }
                }
            }
        } } } }

        // Where neighbouring bones disagree the photo would be smeared; leave those places bare.
        for y in 1..<H - 1 { for x in 1..<W - 1 where map[y * W + x].x >= 0 && map[y * W + x + 1].x >= 0 && map[(y + 1) * W + x].x >= 0 {
            let c = map[y * W + x], dx = map[y * W + x + 1] - c, dy = map[(y + 1) * W + x] - c
            let area = abs(dx.x * dy.y - dx.y * dy.x) / (unit * unit), stretch = max(len(dx), len(dy)) / unit
            if (area < 0.14 && !legArea[y * W + x]) || stretch > 4 { trust[y * W + x] = 0 }
        } }

        // Dress the figure, back to front.
        var labels = [UInt8](repeating: 0, count: W * H), pieces: [FormRender.Piece] = [], cover = Plane(width: W, height: H)
        let bare = !hasArmBones
        for g in order {
            let layer = sample(a.raster, g, g.slot == .lower && skirt || g.slot == .full ? skirtMap.isEmpty ? map : skirtMap : map,
                               trust: g.slot == .full && skirt ? nil : trust, width: W, height: H)
            guard let box = layer.alpha.bounds(threshold: 0.4) else { notes.append("\(g.slot.title) could not be placed on The Form."); continue }
            var img = layer.image
            shade(&img, layer.alpha, over: &cover)
            pieces.append(.init(id: g.id, slot: g.slot, image: img.cgImage, bounds: box))
            let n = UInt8(pieces.count)
            for i in labels.indices where layer.alpha.v[i] > 0.4 { labels[i] = n }
        }
        if !bare, !(foreA && foreB), a.garments.contains(where: { $0.slot != .lower }) {
            notes.append("Part of a sleeve was hidden in the photo, so it is left bare here.")
        }
        for g in a.garments where g.isPartial { notes.append("\(g.slot.title) was cut off by the edge of the photo.") }

        // Is the chest dressed the way it was in the photo?
        var dressed: Float = 0, chest: Float = 0
        for y in stride(from: Int(tS.y) + 40, to: Int(tH.y) - 60, by: 4) { for x in stride(from: Int(tS.x) - 60, to: Int(tS.x) + 60, by: 4) {
            chest += 1; if labels[y * W + x] > 0 { dressed += 1 }
        } }
        let hasTop = a.garments.contains { $0.slot != .lower }
        let faithful = !pieces.isEmpty && !turned && (!hasTop || dressed / chest > 0.7) && (hasTop || pieces.count > 0)
        return FormRender(mannequin: form.image.cgImage, pieces: pieces, labels: labels, notes: notes, isFaithful: faithful)
    }

    private static func isSkirt(_ g: DetectedGarment) -> Bool {
        g.slot == .full ? g.descriptor?.categories.first?.name != "Jumpsuit" : (g.descriptor?.categories.first.map { $0.name == "Skirt" && $0.confidence > 0.5 } ?? false)
    }

    private static func sample(_ photo: Raster, _ g: DetectedGarment, _ map: [SIMD2<Float>], trust: [Float]?, width W: Int, height H: Int) -> (image: Raster, alpha: Plane) {
        var out = Raster(width: W, height: H), alpha = Plane(width: W, height: H)
        let pw = photo.width, ph = photo.height
        out.pixels.withUnsafeMutableBufferPointer { op in alpha.v.withUnsafeMutableBufferPointer { ap in
            photo.pixels.withUnsafeBufferPointer { pp in g.mask.v.withUnsafeBufferPointer { gp in map.withUnsafeBufferPointer { mp in
                nonisolated(unsafe) let op = op, ap = ap, pp = pp, gp = gp, mp = mp
                DispatchQueue.concurrentPerform(iterations: H) { y in
                    for x in 0..<W {
                        let i = y * W + x, s = mp[i] - SIMD2(0.5, 0.5)
                        guard s.x >= 0, s.y >= 0, s.x < Float(pw - 1), s.y < Float(ph - 1) else { continue }
                        let x0 = Int(s.x), y0 = Int(s.y), fx = s.x - Float(x0), fy = s.y - Float(y0)
                        var c = SIMD4<Float>(repeating: 0)
                        // Weighting colour by the mask keeps background out of the edges.
                        for (dx, dy, w) in [(0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)] {
                            let k = (y0 + dy) * pw + x0 + dx, m = gp[k] * w
                            c += SIMD4(Float(pp[k * 4]) * m, Float(pp[k * 4 + 1]) * m, Float(pp[k * 4 + 2]) * m, m)
                        }
                        let a = c.w * (trust?[i] ?? 1)
                        guard a > 0.01 else { continue }
                        let f = a / c.w
                        op[i * 4] = UInt8(min(255, c.x * f)); op[i * 4 + 1] = UInt8(min(255, c.y * f)); op[i * 4 + 2] = UInt8(min(255, c.z * f)); op[i * 4 + 3] = UInt8(min(255, a * 255))
                        ap[i] = a
                    }
                }
            } } }
        } }
        // Remove crumbs left by the warp.
        let kept = alpha.keepingLargeComponents(fraction: 0.04)
        for i in kept.v.indices where kept.v[i] == 0 && alpha.v[i] > 0 { for k in 0..<4 { out.pixels[i * 4 + k] = 0 } }
        return (out, kept)
    }

    /// Adds a soft contact shadow under the piece, so cloth sits on the figure instead of floating.
    private static func shade(_ img: inout Raster, _ alpha: Plane, over cover: inout Plane) {
        let soft = alpha.blurred(radius: 7), W = alpha.width
        for i in alpha.v.indices {
            let up = i - W * 7, sh = (up >= 0 ? soft.v[up] : 0) * 0.42 * (1 - alpha.v[i])
            if sh > 0.004 { img.pixels[i * 4 + 3] = UInt8(min(255, Float(img.pixels[i * 4 + 3]) + sh * 255)) }
            cover.v[i] = max(cover.v[i], alpha.v[i])
        }
    }
}
