import CoreGraphics
import Foundation

public enum MannequinStyle: String, Codable, CaseIterable, Sendable {
    case neutral, masculine, feminine
    public var title: String { rawValue.capitalized }
}

/// The Form itself: an original, faceless, matte figure sculpted from smoothly blended
/// ellipsoids and tapered limbs, lit by one soft gallery light. No artwork files, no likeness.
public struct Mannequin: Sendable {
    public static let width = 900, height = 1640
    public let style: MannequinStyle
    /// Limb outline radius on the canvas at each joint; clothes are fitted to these.
    static func radii(_ s: MannequinStyle) -> (chest: Float, waist: Float, seat: Float, thigh: Float, knee: Float, ankle: Float, arm: Float, wrist: Float) {
        switch s {
        case .masculine: (98, 79, 80, 53, 36, 21, 40, 19)
        case .feminine: (80, 62, 86, 52, 33, 19, 32, 15)
        case .neutral: (89, 70, 81, 51, 34, 20, 36, 17)
        }
    }

    /// The figure standing the way the wearer stood: arms follow the photo, legs only a little,
    /// proportions and position never change. Cloth then needs very little bending.
    public static func posed(_ s: MannequinStyle, like pose: Pose) -> Mannequin {
        guard let torso = pose.torsoLength else { return style(s) }
        var j = skeleton(s), heading: [Joint: CGFloat] = [:]
        // Angles are read against the wearer's own spine, so a tilted camera changes nothing.
        let top = mid(pose[.shoulderA]!, pose[.shoulderB]!), base = mid(pose[.hipA]!, pose[.hipB]!)
        let lean = atan2(base.x - top.x, base.y - top.y)
        func place(_ from: Joint, _ to: Joint, sway: CGFloat?, shortest: CGFloat, unit: CGFloat) {
            guard let a = pose[from], let b = pose[to], let ja = j[from], let rest = skeleton(s)[from], let restTo = skeleton(s)[to] else {
                // Not visible: carry on in the direction of the limb above it, or hang naturally.
                if let ja = j[from], let r = skeleton(s)[from], let t = skeleton(s)[to] {
                    let l = r.distance(to: t)
                    if let d = heading[from], sway == nil { j[to] = CGPoint(x: ja.x + sin(d) * l, y: ja.y + cos(d) * l) }
                    else { j[to] = CGPoint(x: ja.x + t.x - r.x, y: ja.y + t.y - r.y) }
                }
                return
            }
            let length = rest.distance(to: restTo), restAngle = atan2(restTo.x - rest.x, restTo.y - rest.y)
            var angle = atan2(b.x - a.x, b.y - a.y) - lean
            while angle - restAngle > .pi { angle -= 2 * .pi }; while angle - restAngle < -.pi { angle += 2 * .pi }
            if let sway { angle = max(restAngle - sway, min(restAngle + sway, angle)) }
            // Arms held straight out would leave the frame; bring them in to 55 degrees.
            if sway == nil, abs(angle) > 0.96, abs(angle) < 1.9, from == .shoulderA || from == .shoulderB { angle = angle > 0 ? 0.96 : -0.96 }
            let l = length * max(shortest, min(1, a.distance(to: b) / (length * unit)))
            j[to] = CGPoint(x: ja.x + sin(angle) * l, y: ja.y + cos(angle) * l); heading[to] = angle
        }
        let unit = torso / 418
        for (sh, el, wr) in [(Joint.shoulderA, Joint.elbowA, Joint.wristA), (.shoulderB, .elbowB, .wristB)] {
            place(sh, el, sway: nil, shortest: 0.6, unit: unit); place(el, wr, sway: nil, shortest: 0.5, unit: unit)
        }
        for (h, k, a) in [(Joint.hipA, Joint.kneeA, Joint.ankleA), (.hipB, .kneeB, .ankleB)] {
            place(h, k, sway: 0.16, shortest: 1, unit: unit); place(k, a, sway: 0.14, shortest: 1, unit: unit)
        }
        return Mannequin(s, joints: j)
    }

    public let joints: [Joint: CGPoint]
    public let image: Raster
    /// 0...1 inside the figure.
    public let alpha: Plane

    private struct Limb { let a, b: SIMD3<Float>; let ra, rb: Float; let flat: Float; let group: Int }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var cache: [MannequinStyle: Mannequin] = [:]
    public static func style(_ s: MannequinStyle) -> Mannequin {
        lock.withLock {
            if let m = cache[s] { return m }
            let m = Mannequin(s); cache[s] = m; return m
        }
    }

    static func skeleton(_ s: MannequinStyle) -> [Joint: CGPoint] {
        let sh: CGFloat = s == .masculine ? 124 : s == .feminine ? 104 : 114
        let hip: CGFloat = s == .masculine ? 60 : s == .feminine ? 64 : 61
        let c: CGFloat = 450
        func pair(_ a: Joint, _ b: Joint, _ dx: CGFloat, _ y: CGFloat, _ d: inout [Joint: CGPoint]) { d[a] = CGPoint(x: c - dx, y: y); d[b] = CGPoint(x: c + dx, y: y) }
        var d: [Joint: CGPoint] = [.nose: CGPoint(x: c, y: 190), .neck: CGPoint(x: c, y: 334)]
        pair(.shoulderA, .shoulderB, sh, 382, &d)
        pair(.elbowA, .elbowB, sh + 66, 596, &d)
        pair(.wristA, .wristB, sh + 104, 794, &d)
        pair(.hipA, .hipB, hip, 800, &d)
        pair(.kneeA, .kneeB, hip + 15, 1138, &d)
        pair(.ankleA, .ankleB, hip + 21, 1478, &d)
        return d
    }

    init(_ s: MannequinStyle, joints posed: [Joint: CGPoint]? = nil) {
        let joints = posed ?? Self.skeleton(s)
        style = s; self.joints = joints
        let W = Self.width, H = Self.height, c: Float = 450
        let m = s == .masculine, f = s == .feminine
        func p(_ j: Joint, _ z: Float = 0) -> SIMD3<Float> { let q = joints[j]!; return SIMD3(Float(q.x), Float(q.y), z) }
        var limbs: [Limb] = []
        func add(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ ra: Float, _ rb: Float, flat: Float = 1, group: Int) { limbs.append(Limb(a: a, b: b, ra: ra, rb: rb, flat: flat, group: group)) }
        let r = Self.radii(s), chest = r.chest, waist = r.waist, seat = r.seat
        // Head and neck
        add([c, 146, 0], [c, 200, 6], 64, 45, group: 0)
        add([c, 220, -6], [c, 330, -8], 33, 36, group: 1); add([c, 330, -8], [c, 372, -8], 36, 60, flat: 0.7, group: 1)
        // Torso
        add([c, 372, -4], [c, 372, -4], 74, 74, flat: 0.62, group: 12)
        add([c - Float(m ? 78 : f ? 62 : 70), 392, -2], [c + Float(m ? 78 : f ? 62 : 70), 392, -2], 46, 46, group: 2)
        add([c, 470, 0], [c, 640, 0], chest, waist, flat: 0.72, group: 3)
        add([c, 640, 0], [c, 770, 0], waist, seat, flat: 0.72, group: 3)
        add([c, 770, 0], [c, 812, 0], seat, seat - 6, flat: 0.72, group: 3)
        if f { for d in [Float(-38), 38] { add([c + d, 488, 16], [c + d, 500, 20], 46, 46, flat: 0.86, group: d < 0 ? 4 : 5) } }
        for (sJ, eJ, wJ, dir) in [(Joint.shoulderA, Joint.elbowA, Joint.wristA, Float(-1)), (.shoulderB, .elbowB, .wristB, 1)] {
            let k: Float = m ? 1.1 : f ? 0.88 : 1
            // An arm crossing the body passes in front of it.
            func front(_ q: SIMD3<Float>) -> Float { let d = abs(q.x - c); return q.y > 400 && q.y < 860 ? max(0, min(1, (chest + 30 - d) / 60)) * 74 : 0 }
            var e = p(eJ, -8), w = p(wJ, 4); e.z += front(e); w.z += front(w)
            add(p(sJ, -4), e, 41 * k, 30 * k, group: 6 + Int(dir))
            add(e, w, 30 * k, 19 * k, group: 6 + Int(dir))
            var u = w - e; u.z = 0; u /= max(1, (u * u).sum().squareRoot())
            add(w, w + u * 58 + [0, 0, 3], 19 * k, 18 * k, flat: 0.75, group: 6 + Int(dir))
            add(w + u * 58 + [0, 0, 3], w + u * 100, 18 * k, 8 * k, flat: 0.75, group: 6 + Int(dir))
        }
        for (hJ, kJ, aJ, dir) in [(Joint.hipA, Joint.kneeA, Joint.ankleA, Float(-1)), (.hipB, .kneeB, .ankleB, 1)] {
            let calf = p(kJ) * 0.68 + p(aJ) * 0.32 + [dir * 3, 0, -6]
            add(p(hJ) + [0, 14, 0], p(kJ), r.thigh, r.knee, group: 9 + Int(dir))
            add(p(kJ), calf, r.knee, r.knee * 1.02, group: 9 + Int(dir))
            add(calf, p(aJ), r.knee * 1.02, r.ankle, group: 9 + Int(dir))
            add(p(aJ) + [0, 14, 0], p(aJ) + [dir * 10, 62, 40], r.ankle * 1.08, r.ankle * 1.2, group: 9 + Int(dir))
        }

        // Height field: every limb is the front of a tapered capsule. Capsules of one group form a
        // continuous limb and simply join; different groups melt into each other.
        var z = [Float](repeating: -1e4, count: W * H), cover = [Float](repeating: 0, count: W * H)
        let boxes = limbs.map { l in (min(l.a.x - l.ra, l.b.x - l.rb) - 40, max(l.a.x + l.ra, l.b.x + l.rb) + 40, min(l.a.y - l.ra, l.b.y - l.rb) - 40, max(l.a.y + l.ra, l.b.y + l.rb) + 40) }
        z.withUnsafeMutableBufferPointer { zp in cover.withUnsafeMutableBufferPointer { cp in
            nonisolated(unsafe) let zp = zp, cp = cp
            DispatchQueue.concurrentPerform(iterations: H) { y in
                for x in 0..<W {
                    let fx = Float(x) + 0.5, fy = Float(y) + 0.5
                    var top: Float = -1e4, d: Float = 1e4, partTop: Float = -1e4, partD: Float = 1e4, group = -1
                    func close() {
                        guard partD < 5e3 else { return }
                        let k: Float = 20, h = max(0, min(1, 0.5 + 0.5 * (d - partD) / k))
                        d = d > 5e3 ? partD : d * (1 - h) + partD * h - k * h * (1 - h)
                        let kz: Float = 34, hz = max(0, min(1, 0.5 + 0.5 * (partTop - top) / kz))
                        top = top < -5e3 ? partTop : top * (1 - hz) + partTop * hz + kz * hz * (1 - hz)
                        partTop = -1e4; partD = 1e4
                    }
                    for (i, l) in limbs.enumerated() {
                        if l.group != group { close(); group = l.group }
                        let b = boxes[i]
                        if fx < b.0 || fx > b.1 || fy < b.2 || fy > b.3 { continue }
                        let ab = SIMD2(l.b.x - l.a.x, l.b.y - l.a.y), ap = SIMD2(fx - l.a.x, fy - l.a.y)
                        let len = ab.x * ab.x + ab.y * ab.y
                        let t = len > 0 ? max(0, min(1, (ap.x * ab.x + ap.y * ab.y) / len)) : 0
                        let e = t * t * (3 - 2 * t)
                        let q = ap - ab * t, dist = (q.x * q.x + q.y * q.y).squareRoot(), r = l.ra + (l.rb - l.ra) * e
                        let sd = dist - r
                        partD = min(partD, sd)
                        partTop = max(partTop, max(0, r * r - dist * dist).squareRoot() * l.flat + l.a.z + (l.b.z - l.a.z) * t - (sd > 0 ? sd * 2 : 0))
                    }
                    close()
                    zp[y * W + x] = top; cp[y * W + x] = max(0, min(1, 0.5 - d))
                }
            }
        } }
        var field = Plane(width: W, height: H, values: zip(z, cover).map { $1 > 0 ? max(-60, $0) : -60 })
        // Melt the joints: blur the relief inside the outline only, so edges stay crisp.
        func melted(_ r: Int) -> Plane {
            var a = Plane(width: W, height: H, values: zip(field.v, cover).map { ($0 + 60) * $1 }).blurred(radius: r)
            let b = Plane(width: W, height: H, values: cover).blurred(radius: r)
            for i in a.v.indices { a.v[i] = b.v[i] > 0.001 ? a.v[i] / b.v[i] - 60 : -60 }
            return a
        }
        let soft = melted(13), broad = melted(26)
        for i in field.v.indices { field.v[i] = cover[i] > 0 ? 0.35 * field.v[i] + 0.65 * soft.v[i] : -60 }
        field = field.blurred(radius: 2)
        var out = Raster(width: W, height: H)
        let L = SIMD3<Float>(-0.42, -0.62, 0.66)
        for y in 0..<H { for x in 0..<W {
            let i = y * W + x, a = cover[i]; if a <= 0 { continue }
            let x0 = max(0, x - 2), x1 = min(W - 1, x + 2), y0 = max(0, y - 2), y1 = min(H - 1, y + 2)
            var n = SIMD3<Float>(field[x0, y] - field[x1, y], field[x, y0] - field[x, y1], 5.2)
            n /= (n * n).sum().squareRoot()
            let lambert = max(0, (n * L).sum()), sky = 0.5 - 0.5 * n.y
            let ao = max(-1, min(1, (field[x, y] - broad[x, y]) / 22))
            // Matte limestone: soft key light, warm bounce, no highlight.
            var v = 0.44 + 0.42 * lambert + 0.12 * sky + 0.05 * ao
            v += (Float((x &* 73 ^ y &* 151 ^ (x &* y) >> 3) & 15) - 7.5) * 0.0007
            v = max(0, min(1, v))
            let rgb = SIMD3<Float>(0.905, 0.875, 0.825) * v * 1.06 + SIMD3<Float>(0.02, 0.012, 0) * (1 - v)
            for k in 0..<3 { out.pixels[i * 4 + k] = UInt8(max(0, min(1, rgb[k])) * a * 255) }
            out.pixels[i * 4 + 3] = UInt8(a * 255)
        } }
        image = out
        alpha = Plane(width: W, height: H, values: cover)
    }
}
