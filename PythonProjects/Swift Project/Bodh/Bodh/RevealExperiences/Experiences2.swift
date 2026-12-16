import SwiftUI
import BodhKit

// Bengal Tiger, Pichwai Cow, Floating Diya, Rangoli, Palm-Leaf Manuscript, Monsoon.
extension RevealArt {

    /// 7. Gond-inspired forest: leaves patterned with dots and dashes part to show a tiger.
    static func tiger(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.forestDeep, Color(red: 0.1, green: 0.22, blue: 0.16))
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.5)
        // tiger
        let orange = Color(red: 0.88, green: 0.5, blue: 0.16)
        gc.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.28, y: c.y - w * 0.02, width: w * 0.5, height: w * 0.24)), with: .color(orange))
        for i in 0..<7 {
            var st = Path(); let x = c.x - w * 0.22 + CGFloat(i) * w * 0.06
            st.move(to: CGPoint(x: x, y: c.y)); st.addQuadCurve(to: CGPoint(x: x + 8, y: c.y + w * 0.18), control: CGPoint(x: x - 10, y: c.y + w * 0.09))
            gc.stroke(st, with: .color(BodhColor.charcoal), lineWidth: 4)
        }
        let head = CGPoint(x: c.x + w * 0.22, y: c.y - w * 0.02)
        for dx in [-0.07, 0.07] { gc.fill(circle(CGPoint(x: head.x + w * CGFloat(dx), y: head.y - w * 0.09), w * 0.035), with: .color(orange)) }
        gc.fill(circle(head, w * 0.11), with: .color(orange))
        gc.fill(Path(ellipseIn: CGRect(x: head.x - w * 0.06, y: head.y + w * 0.01, width: w * 0.12, height: w * 0.08)), with: .color(BodhColor.ivory))
        for dx in [-0.04, 0.04] {
            gc.fill(circle(CGPoint(x: head.x + w * CGFloat(dx), y: head.y - w * 0.02), 5), with: .color(BodhColor.gold))
            gc.fill(circle(CGPoint(x: head.x + w * CGFloat(dx), y: head.y - w * 0.02), 2.5), with: .color(BodhColor.charcoal))
        }
        // dotted Gond fill on the body
        for i in 0..<24 { gc.fill(circle(CGPoint(x: c.x - w * 0.2 + CGFloat(i % 12) * w * 0.035, y: c.y + w * 0.06 + CGFloat(i / 12) * 14), 1.5), with: .color(BodhColor.ivory.opacity(0.7))) }
        // leaves cover the clearing and move aside
        var rng = SplitMix64(seed: 7)
        for i in 0..<26 {
            let left = i % 2 == 0
            let bx = CGFloat(rng.next() % 1000) / 1000 * w * 0.6 + (left ? 0 : w * 0.4)
            let by = CGFloat(rng.next() % 1000) / 1000 * h * 0.5 + h * 0.25
            let shift = CGFloat(p) * w * 0.7 * (left ? -1 : 1)
            let base = CGPoint(x: bx + shift, y: by + CGFloat(s.sway(1 + Double(i % 3), 3)))
            let a = (left ? -2.4 : -0.7) + Double(rng.next() % 100) / 200
            let fill = i % 3 == 0 ? BodhColor.forest : Color(red: 0.2, green: 0.42, blue: 0.26)
            leaf(gc, base: base, angle: a, length: w * 0.26, width: w * 0.08, fill: fill, vein: BodhColor.gold.opacity(0.6))
            for d in 0..<4 {
                let pt = CGPoint(x: base.x + CGFloat(cos(a)) * w * CGFloat(0.06 + Double(d) * 0.045), y: base.y + CGFloat(sin(a)) * w * CGFloat(0.06 + Double(d) * 0.045))
                gc.fill(circle(pt, 2), with: .color(BodhColor.ivory.opacity(0.6)))
            }
        }
    }

    /// 8. Pichwai-inspired cow, garlanded, with lotus flowers blooming into a frame with each tap.
    static func cow(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.07, green: 0.2, blue: 0.24), BodhColor.indigo)
        border(gc, size, color: BodhColor.gold)
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.48)
        // flowers form a ring, appearing with progress
        let ring = 18
        for i in 0..<Int((Double(ring) * p).rounded(.up)) {
            let a = Double(i) / Double(ring) * 2 * .pi - .pi / 2
            let fc = CGPoint(x: c.x + CGFloat(cos(a)) * w * 0.38, y: c.y + CGFloat(sin(a)) * w * 0.38)
            for k in 0..<6 {
                gc.fill(petal(base: fc, angle: Double(k) / 6 * 2 * .pi + s.time * 0.2, length: w * 0.04, width: w * 0.014),
                        with: .color(i % 2 == 0 ? Color(red: 0.95, green: 0.75, blue: 0.78) : BodhColor.ivory))
            }
            gc.fill(circle(fc, 3.5), with: .color(BodhColor.gold))
        }
        // cow: white body, gentle head lowered, garland
        let white = BodhColor.ivory
        gc.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.2, y: c.y - w * 0.06, width: w * 0.36, height: w * 0.18)), with: .color(white))
        for x in [-0.15, -0.07, 0.05, 0.12] { gc.fill(Path(roundedRect: CGRect(x: c.x + w * CGFloat(x), y: c.y + w * 0.08, width: w * 0.035, height: w * 0.13), cornerRadius: 5), with: .color(white)) }
        let head = CGPoint(x: c.x - w * 0.23, y: c.y - w * 0.02)
        gc.fill(Path(ellipseIn: CGRect(x: head.x - w * 0.06, y: head.y - w * 0.04, width: w * 0.1, height: w * 0.13)), with: .color(white))
        var horn = Path(); horn.move(to: CGPoint(x: head.x - w * 0.03, y: head.y - w * 0.03)); horn.addQuadCurve(to: CGPoint(x: head.x - w * 0.06, y: head.y - w * 0.09), control: CGPoint(x: head.x - w * 0.07, y: head.y - w * 0.04))
        gc.stroke(horn, with: .color(BodhColor.goldDeep), lineWidth: 3)
        gc.fill(circle(CGPoint(x: head.x - w * 0.025, y: head.y + w * 0.01), 2.5), with: .color(BodhColor.ink))
        var garland = Path(); garland.move(to: CGPoint(x: head.x + w * 0.03, y: head.y - w * 0.02)); garland.addQuadCurve(to: CGPoint(x: head.x + w * 0.05, y: head.y + w * 0.1), control: CGPoint(x: head.x + w * 0.09, y: head.y + w * 0.05))
        gc.stroke(garland, with: .color(BodhColor.saffron), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [2, 4]))
        // spots in the Pichwai manner
        for i in 0..<5 { gc.fill(circle(CGPoint(x: c.x - w * 0.12 + CGFloat(i) * w * 0.05, y: c.y + CGFloat(i % 2) * 10), 4), with: .color(BodhColor.terracotta.opacity(0.5))) }
    }

    /// 9. An unlit clay diya; holding lights the flame and the light spreads outward.
    static func diya(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.05, green: 0.05, blue: 0.08), BodhColor.charcoal)
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.56)
        glow(gc, at: CGPoint(x: c.x, y: c.y - 40), radius: w * (0.1 + 0.9 * CGFloat(p)), color: BodhColor.saffron, opacity: 0.15 + 0.45 * p)
        // reflection on water
        gc.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.3, y: c.y + 28, width: w * 0.6, height: 22)), with: .color(BodhColor.saffron.opacity(0.12 * p)))
        // lamp
        var lamp = Path()
        lamp.move(to: CGPoint(x: c.x - w * 0.17, y: c.y - 6))
        lamp.addQuadCurve(to: CGPoint(x: c.x + w * 0.17, y: c.y - 6), control: CGPoint(x: c.x, y: c.y + w * 0.17))
        lamp.addQuadCurve(to: CGPoint(x: c.x + w * 0.22, y: c.y - 22), control: CGPoint(x: c.x + w * 0.21, y: c.y - 8))
        lamp.addLine(to: CGPoint(x: c.x - w * 0.17, y: c.y - 6))
        gc.fill(lamp, with: .linearGradient(Gradient(colors: [BodhColor.terracotta, Color(red: 0.45, green: 0.2, blue: 0.12)]), startPoint: CGPoint(x: c.x, y: c.y - 10), endPoint: CGPoint(x: c.x, y: c.y + 50)))
        for i in 0..<9 { gc.fill(circle(CGPoint(x: c.x - w * 0.12 + CGFloat(i) * w * 0.03, y: c.y + 8 + CGFloat(abs(i - 4)) * -2), 2), with: .color(BodhColor.gold.opacity(0.7))) }
        // wick and flame
        let wick = CGPoint(x: c.x + w * 0.17, y: c.y - 22)
        gc.fill(circle(wick, 3), with: .color(BodhColor.charcoal))
        guard p > 0.02 else { return }
        let fh = CGFloat(18 + 56 * p) * CGFloat(1 + s.sway(9, 0.06))
        var flame = Path()
        flame.move(to: CGPoint(x: wick.x, y: wick.y - fh))
        flame.addQuadCurve(to: CGPoint(x: wick.x, y: wick.y), control: CGPoint(x: wick.x + fh * 0.45, y: wick.y - fh * 0.25))
        flame.addQuadCurve(to: CGPoint(x: wick.x, y: wick.y - fh), control: CGPoint(x: wick.x - fh * 0.45, y: wick.y - fh * 0.25))
        gc.fill(flame, with: .linearGradient(Gradient(colors: [BodhColor.ivory, BodhColor.saffron, Color(red: 0.85, green: 0.3, blue: 0.1)]),
                                             startPoint: wick, endPoint: CGPoint(x: wick.x, y: wick.y - fh)))
        glow(gc, at: CGPoint(x: wick.x, y: wick.y - fh * 0.4), radius: fh * 1.6, color: BodhColor.ivory, opacity: 0.4)
    }

    /// 10. A partly drawn rangoli; tracing completes its rings of colour.
    static func rangoli(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.32, green: 0.18, blue: 0.14), Color(red: 0.22, green: 0.12, blue: 0.1))
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.47)
        // kolam dot grid
        for i in -4...4 { for j in -4...4 where abs(i) + abs(j) <= 6 {
            gc.fill(circle(CGPoint(x: c.x + CGFloat(i) * w * 0.09, y: c.y + CGFloat(j) * w * 0.09), 2), with: .color(BodhColor.ivory.opacity(0.4)))
        } }
        let colors = [BodhColor.saffron, Color(red: 0.85, green: 0.25, blue: 0.4), BodhColor.peacock, Color(red: 0.35, green: 0.65, blue: 0.3), BodhColor.gold]
        for ring in 0..<5 {
            let r = w * (0.08 + CGFloat(ring) * 0.07)
            let start = 0.3 // already drawn part
            let amount = start + (1 - start) * s.ease(Double(ring) * 0.1, 0.6 + Double(ring) * 0.1)
            let n = 8 + ring * 4
            for i in 0..<Int(Double(n) * amount) {
                let a = Double(i) / Double(n) * 2 * .pi
                gc.fill(petal(base: CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.6, y: c.y + CGFloat(sin(a)) * r * 0.6), angle: a, length: r * 0.55, width: r * 0.14),
                        with: .color(colors[ring % colors.count]))
            }
        }
        gc.fill(circle(c, w * 0.05), with: .color(BodhColor.ivory))
        if let t = s.touch { gc.fill(circle(t, 6), with: .color(BodhColor.gold.opacity(0.8))) }
        if p > 0.6 { dottedRing(gc, center: c, radius: w * 0.42, count: 48, dot: 2.5, color: BodhColor.gold, phase: s.time * 0.2) }
    }

    /// 11. Stacked palm-leaf folios tied with cord; swiping down fans the leaves apart.
    /// The marks on the leaves are abstract decoration, not script.
    static func manuscript(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.maroon, Color(red: 0.25, green: 0.1, blue: 0.1))
        let p = s.ease(0, 1)
        let leaves = 7
        for i in (0..<leaves).reversed() {
            let k = CGFloat(i) - CGFloat(leaves - 1) / 2
            let y = h * 0.47 + k * (4 + 46 * CGFloat(p))
            var g = gc
            g.translateBy(x: w / 2, y: y)
            g.rotate(by: .degrees(Double(k) * 2.5 * p))
            let r = CGRect(x: -w * 0.42, y: -18, width: w * 0.84, height: 36)
            g.fill(Path(roundedRect: r, cornerRadius: 16), with: .linearGradient(Gradient(colors: [Color(red: 0.86, green: 0.74, blue: 0.5), Color(red: 0.76, green: 0.62, blue: 0.38)]), startPoint: CGPoint(x: 0, y: -18), endPoint: CGPoint(x: 0, y: 18)))
            for hole in [-0.25, 0.25] { g.fill(circle(CGPoint(x: w * CGFloat(hole), y: 0), 3), with: .color(BodhColor.ink.opacity(0.7))) }
            for line in 0..<2 {
                var marks = Path()
                for x in stride(from: -w * 0.36, to: w * 0.36, by: 9) where abs(x - w * 0.25) > 10 && abs(x + w * 0.25) > 10 {
                    let yy = CGFloat(line) * 12 - 6
                    marks.move(to: CGPoint(x: x, y: yy)); marks.addLine(to: CGPoint(x: x + 5, y: yy - 2))
                }
                g.stroke(marks, with: .color(BodhColor.ink.opacity(0.35 * (1 - p * 0.6))), lineWidth: 1)
            }
        }
        // cord through the holes
        for hole in [-0.25, 0.25] {
            var cord = Path(); cord.move(to: CGPoint(x: w / 2 + w * CGFloat(hole), y: h * 0.47 - 30 - CGFloat(p) * 150))
            cord.addLine(to: CGPoint(x: w / 2 + w * CGFloat(hole), y: h * 0.47 + 30 + CGFloat(p) * 150))
            gc.stroke(cord, with: .color(BodhColor.saffron.opacity(1 - p * 0.7)), lineWidth: 2)
        }
    }

    /// 12. Rajput-miniature monsoon: rain slants with the phone's tilt (or the drag) and clears.
    static func monsoon(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        let p = s.ease(0, 1)
        background(gc, size, RevealArt.mix(BodhColor.indigo, Color(red: 0.55, green: 0.65, blue: 0.72), p), BodhColor.forest)
        // hills
        for (i, col) in [Color(red: 0.2, green: 0.42, blue: 0.3), BodhColor.forest].enumerated() {
            var hill = Path(); let base = h * (0.66 + CGFloat(i) * 0.08)
            hill.move(to: CGPoint(x: 0, y: base))
            hill.addCurve(to: CGPoint(x: w, y: base - 20), control1: CGPoint(x: w * 0.3, y: base - 70), control2: CGPoint(x: w * 0.6, y: base + 30))
            hill.addLine(to: CGPoint(x: w, y: h)); hill.addLine(to: CGPoint(x: 0, y: h))
            gc.fill(hill, with: .color(col))
        }
        // clouds drift apart as it clears
        for i in 0..<6 {
            let x = w * CGFloat(i) / 5 + CGFloat(i % 2 == 0 ? -1 : 1) * CGFloat(p) * w * 0.4
            for k in 0..<3 { gc.fill(circle(CGPoint(x: x + CGFloat(k) * 22, y: h * 0.2 + CGFloat(k % 2) * 10), 34), with: .color(Color(red: 0.25, green: 0.28, blue: 0.38).opacity(0.9 - p * 0.5))) }
        }
        // rain streaks
        let slant = CGFloat(s.tilt.dx) * 30 + 10
        let drops = Int(160 * (1 - p * 0.8) * s.intensity)
        var rng = SplitMix64(seed: 12)
        var rain = Path()
        for _ in 0..<drops {
            let x0 = CGFloat(rng.next() % 1000) / 1000 * w
            let y0 = (CGFloat(rng.next() % 1000) / 1000 * h + CGFloat(s.time * 500)).truncatingRemainder(dividingBy: h)
            rain.move(to: CGPoint(x: x0, y: y0)); rain.addLine(to: CGPoint(x: x0 + slant * 0.4, y: y0 + 16))
        }
        gc.stroke(rain, with: .color(BodhColor.ivory.opacity(0.4)), lineWidth: 1)
        // ripples and the clearing light
        for i in 0..<4 { let r = CGFloat((s.time * 30 + Double(i) * 20).truncatingRemainder(dividingBy: 80)); gc.stroke(Path(ellipseIn: CGRect(x: w * 0.5 - r, y: h * 0.86 - r * 0.2, width: r * 2, height: r * 0.4)), with: .color(BodhColor.ivory.opacity(0.25)), lineWidth: 1) }
        if p > 0.4 { glow(gc, at: CGPoint(x: w / 2, y: h * 0.35), radius: w * 0.6, color: BodhColor.gold, opacity: 0.35 * (p - 0.4)) }
    }

    static func mix(_ a: Color, _ b: Color, _ t: Double) -> Color {
        let ua = UIColor(a), ub = UIColor(b)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0, r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        ua.getRed(&r1, green: &g1, blue: &b1, alpha: &a1); ub.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let k = CGFloat(t)
        return Color(red: Double(r1 + (r2 - r1) * k), green: Double(g1 + (g2 - g1) * k), blue: Double(b1 + (b2 - b1) * k))
    }
}
