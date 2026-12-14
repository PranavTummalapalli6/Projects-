import SwiftUI
import BodhKit

// Himalayan Sunrise, Ornamental Doors, Stepwell, Banyan Tree, River Journey, Jali Window.
extension RevealArt {

    /// 13. Layered Pahari-style mountains; swiping up raises the sun and warms the sky.
    static func sunrise(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        let p = s.ease(0, 1)
        background(gc, size, mix(Color(red: 0.08, green: 0.1, blue: 0.22), Color(red: 0.98, green: 0.82, blue: 0.6), p), mix(BodhColor.indigo, BodhColor.saffron, p))
        let sun = CGPoint(x: w * 0.5, y: lerp(h * 0.72, h * 0.3, p))
        glow(gc, at: sun, radius: w * 0.6, color: BodhColor.ivory, opacity: 0.5 * p)
        gc.fill(circle(sun, w * 0.12), with: .color(mix(BodhColor.saffron, BodhColor.ivory, p)))
        let layers: [(CGFloat, Color)] = [(0.52, Color(red: 0.36, green: 0.4, blue: 0.55)), (0.6, BodhColor.indigo), (0.7, BodhColor.forest), (0.8, BodhColor.forestDeep)]
        for (i, (y, col)) in layers.enumerated() {
            var m = Path(); let base = h * y
            m.move(to: CGPoint(x: 0, y: base + 40))
            let peaks = 3 + i
            for k in 0..<peaks {
                let x0 = w * CGFloat(k) / CGFloat(peaks), x1 = w * CGFloat(k + 1) / CGFloat(peaks)
                let peakY = base - CGFloat(60 + (k * 37 + i * 23) % 70)
                m.addLine(to: CGPoint(x: (x0 + x1) / 2, y: peakY)); m.addLine(to: CGPoint(x: x1, y: base + 30))
                if i == 0 {
                    var snow = Path(); snow.move(to: CGPoint(x: (x0 + x1) / 2 - 14, y: peakY + 18)); snow.addLine(to: CGPoint(x: (x0 + x1) / 2, y: peakY)); snow.addLine(to: CGPoint(x: (x0 + x1) / 2 + 14, y: peakY + 18)); snow.closeSubpath()
                    gc.fill(snow, with: .color(BodhColor.ivory.opacity(0.6 + 0.4 * p)))
                }
            }
            m.addLine(to: CGPoint(x: w, y: h)); m.addLine(to: CGPoint(x: 0, y: h))
            gc.fill(m, with: .color(mix(col, BodhColor.terracotta, p * 0.25 * Double(3 - i) / 3)))
        }
        // birds
        for i in 0..<Int(5 * p) {
            var b = Path(); let x = w * 0.2 + CGFloat(i) * 30 + CGFloat(s.time * 10), y = h * 0.25 + CGFloat(i % 2) * 12
            b.move(to: CGPoint(x: x - 6, y: y)); b.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - 3, y: y - 4)); b.addQuadCurve(to: CGPoint(x: x + 6, y: y), control: CGPoint(x: x + 3, y: y - 4))
            gc.stroke(b, with: .color(BodhColor.ink.opacity(0.6)), lineWidth: 1.2)
        }
    }

    /// 14. Carved wooden doors (secular architectural ornament); swiping outward opens them to light.
    static func doors(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.sandstone, Color(red: 0.6, green: 0.45, blue: 0.3))
        let p = s.ease(0, 1)
        let frame = CGRect(x: w * 0.12, y: h * 0.16, width: w * 0.76, height: h * 0.62)
        // arch and light beyond
        var arch = Path(); arch.addRoundedRect(in: frame, cornerSize: CGSize(width: frame.width / 2, height: frame.width / 2.4))
        gc.fill(arch, with: .color(BodhColor.ivory))
        glow(gc, at: CGPoint(x: frame.midX, y: frame.midY), radius: frame.width * 0.8, color: BodhColor.gold, opacity: 0.6 * p)
        var g = gc; g.clip(to: arch)
        let teak = Color(red: 0.4, green: 0.22, blue: 0.12)
        for side in [-1.0, 1.0] {
            let open = CGFloat(1 - 0.85 * p)
            let pw = frame.width / 2 * open
            let x = side < 0 ? frame.minX : frame.maxX - pw
            let panel = CGRect(x: x, y: frame.minY, width: pw, height: frame.height)
            g.fill(Path(panel), with: .linearGradient(Gradient(colors: [teak, Color(red: 0.3, green: 0.15, blue: 0.08)]), startPoint: CGPoint(x: panel.minX, y: 0), endPoint: CGPoint(x: panel.maxX, y: 0)))
            // carved panels: rosettes in recessed squares
            for row in 0..<5 {
                let cell = CGRect(x: panel.minX + 8 * open, y: panel.minY + frame.height * (0.2 + CGFloat(row) * 0.15), width: max(1, panel.width - 16 * open), height: frame.height * 0.12)
                g.stroke(Path(cell), with: .color(BodhColor.gold.opacity(0.6)), lineWidth: 1.5)
                let rc = CGPoint(x: cell.midX, y: cell.midY)
                for k in 0..<8 { g.fill(petal(base: rc, angle: Double(k) / 8 * 2 * .pi, length: min(cell.width, cell.height) * 0.4, width: 4 * open), with: .color(BodhColor.gold.opacity(0.7))) }
            }
            // studs
            for row in 0..<9 { g.fill(circle(CGPoint(x: side < 0 ? panel.maxX - 6 : panel.minX + 6, y: frame.minY + 20 + CGFloat(row) * frame.height / 9), 3), with: .color(BodhColor.gold)) }
        }
        gc.stroke(arch, with: .color(BodhColor.maroon), lineWidth: 8)
        gc.stroke(arch, with: .color(BodhColor.gold), lineWidth: 2)
    }

    /// 15. A geometric stepwell seen from above; swiping down descends through its terraces.
    static func stepwell(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.sandstone, BodhColor.terracotta)
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.47)
        let levels = 9
        for i in 0..<levels {
            let k = Double(i) / Double(levels)
            let scale = CGFloat(1 - k) * CGFloat(1 + p * 1.6)
            let side = w * 0.95 * scale
            guard side > 4 else { continue }
            let r = CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
            let shade = 0.15 + 0.6 * k
            gc.fill(Path(r), with: .color(mix(BodhColor.sandstone, Color(red: 0.35, green: 0.22, blue: 0.15), shade)))
            gc.stroke(Path(r), with: .color(BodhColor.ink.opacity(0.35)), lineWidth: 1)
            // small stair flights on each side
            for side4 in 0..<4 {
                var g = gc; g.translateBy(x: c.x, y: c.y); g.rotate(by: .degrees(Double(side4) * 90))
                for st in 0..<4 { g.fill(Path(CGRect(x: -side * 0.08, y: side / 2 - CGFloat(st + 1) * side * 0.025, width: side * 0.16, height: 2)), with: .color(BodhColor.ink.opacity(0.25))) }
            }
        }
        let wr = w * CGFloat(0.06 + 0.25 * p)
        gc.fill(Path(CGRect(x: c.x - wr, y: c.y - wr, width: wr * 2, height: wr * 2)), with: .linearGradient(Gradient(colors: [BodhColor.peacock, BodhColor.indigo]), startPoint: CGPoint(x: c.x, y: c.y - wr), endPoint: CGPoint(x: c.x, y: c.y + wr)))
        glow(gc, at: c, radius: wr * 1.6, color: BodhColor.ivory, opacity: 0.35 * p)
    }

    /// 16. Madhubani-style banyan: double outlines and aerial roots grow as the branches are traced.
    static func banyan(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.ivory, Color(red: 0.93, green: 0.85, blue: 0.7))
        let p = s.ease(0, 1)
        let red = Color(red: 0.7, green: 0.15, blue: 0.12), black = BodhColor.ink
        var trunk = Path()
        trunk.move(to: CGPoint(x: w * 0.44, y: h * 0.82)); trunk.addLine(to: CGPoint(x: w * 0.46, y: h * 0.5))
        trunk.move(to: CGPoint(x: w * 0.56, y: h * 0.82)); trunk.addLine(to: CGPoint(x: w * 0.54, y: h * 0.5))
        gc.stroke(trunk, with: .color(black), lineWidth: 3)
        var branches = Path()
        let origin = CGPoint(x: w / 2, y: h * 0.5)
        for (i, a) in [-2.6, -2.1, -1.57, -1.0, -0.5].enumerated() {
            let len = w * (0.34 + CGFloat(i % 2) * 0.06)
            let end = CGPoint(x: origin.x + CGFloat(cos(a)) * len, y: origin.y + CGFloat(sin(a)) * len * 0.75)
            branches.move(to: origin)
            branches.addQuadCurve(to: end, control: CGPoint(x: (origin.x + end.x) / 2, y: min(origin.y, end.y) - 30))
        }
        let shown = branches.trimmedPath(from: 0, to: 0.25 + 0.75 * p)
        gc.stroke(shown, with: .color(black), lineWidth: 6)
        gc.stroke(shown, with: .color(BodhColor.ivory), lineWidth: 2)
        // leaves along grown part
        var rng = SplitMix64(seed: 16)
        for _ in 0..<Int(80 * p) {
            let a = Double(rng.next() % 3140) / 1000 + 3.14
            let r = CGFloat(rng.next() % 1000) / 1000 * w * 0.42
            let pt = CGPoint(x: origin.x + CGFloat(cos(a)) * r, y: origin.y + CGFloat(sin(a)) * r * 0.75)
            leaf(gc, base: pt, angle: a + 1, length: 16, width: 6, fill: Color(red: 0.25, green: 0.5, blue: 0.3), vein: black)
        }
        // aerial roots framing the space below
        for i in 0..<10 {
            let x = w * (0.12 + CGFloat(i) * 0.085)
            var root = Path(); root.move(to: CGPoint(x: x, y: h * 0.42)); root.addLine(to: CGPoint(x: x + CGFloat(s.sway(0.6 + Double(i) * 0.1, 3)), y: h * 0.42 + h * 0.4 * CGFloat(s.ease(0.4, 1))))
            gc.stroke(root, with: .color(red.opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, dash: [6, 3]))
        }
        for k in 0..<2 { var b = Path(); b.addRect(CGRect(x: 16 + CGFloat(k) * 6, y: 56 + CGFloat(k) * 6, width: w - 32 - CGFloat(k) * 12, height: h - 112 - CGFloat(k) * 12)); gc.stroke(b, with: .color(k == 0 ? red : black), lineWidth: 2) }
    }

    /// 17. Kalamkari-style river with fish and lotus motifs; tilting or dragging speeds the flow.
    static func river(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.96, green: 0.9, blue: 0.78), Color(red: 0.9, green: 0.82, blue: 0.66))
        let p = s.ease(0, 1)
        let madder = Color(red: 0.62, green: 0.18, blue: 0.14), ink = BodhColor.ink
        let width = w * CGFloat(0.18 + 0.5 * p)
        var river = Path()
        func cx(_ y: CGFloat) -> CGFloat { w / 2 + sin(y / h * 3 * .pi) * w * 0.18 * CGFloat(1 - p) }
        river.move(to: CGPoint(x: cx(0) - width / 2, y: 0))
        for y in stride(from: CGFloat(0), through: h, by: 10) { river.addLine(to: CGPoint(x: cx(y) - width / 2, y: y)) }
        for y in stride(from: h, through: 0, by: -10) { river.addLine(to: CGPoint(x: cx(y) + width / 2, y: y)) }
        river.closeSubpath()
        gc.fill(river, with: .color(BodhColor.indigo.opacity(0.85)))
        gc.stroke(river, with: .color(ink), lineWidth: 2)
        let flow = s.time * (40 + 160 * p) + Double(s.tilt.dy) * 60
        for i in 0..<14 {
            let y = CGFloat((Double(i) * 70 + flow).truncatingRemainder(dividingBy: Double(h)))
            var wave = Path(); wave.move(to: CGPoint(x: cx(y) - width * 0.3, y: y))
            wave.addQuadCurve(to: CGPoint(x: cx(y) + width * 0.3, y: y), control: CGPoint(x: cx(y), y: y - 10))
            gc.stroke(wave, with: .color(BodhColor.ivory.opacity(0.7)), lineWidth: 1.5)
            if i % 4 == 0 {   // fish
                let f = CGPoint(x: cx(y) + width * 0.15, y: y + 20)
                gc.fill(petal(base: f, angle: .pi / 2, length: 22, width: 6), with: .color(BodhColor.saffron))
            }
        }
        // banks: Kalamkari lotus and leaf motifs
        for i in 0..<8 {
            let y = h * CGFloat(i) / 8 + 30
            for side in [-1.0, 1.0] {
                let x = cx(y) + CGFloat(side) * (width / 2 + 34)
                for k in 0..<5 { gc.fill(petal(base: CGPoint(x: x, y: y), angle: -.pi / 2 + Double(k - 2) * 0.4, length: 18, width: 5), with: .color(madder)) }
                gc.stroke(circle(CGPoint(x: x, y: y), 4), with: .color(ink), lineWidth: 1)
            }
        }
    }

    /// 18. Mughal jali: two pierced-stone lattice screens slide apart; light falls through.
    static func jali(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.98, green: 0.92, blue: 0.78), BodhColor.gold)
        let p = s.ease(0, 1)
        glow(gc, at: CGPoint(x: w / 2, y: h * 0.45), radius: w * 0.8, color: .white, opacity: 0.6)
        let stone = Color(red: 0.88, green: 0.8, blue: 0.68)
        for side in [-1.0, 1.0] {
            let offset = CGFloat(side) * CGFloat(p) * w * 0.55
            let panel = CGRect(x: side < 0 ? 0 : w / 2, y: 0, width: w / 2, height: h)
            var g = gc
            g.translateBy(x: offset, y: 0)
            var solid = Path(panel)
            let cell: CGFloat = w / 7
            var holes = Path()
            var y: CGFloat = cell / 2
            while y < h {
                var x = panel.minX + cell / 2
                while x < panel.maxX {
                    let c = CGPoint(x: x, y: y)
                    // eight-pointed star opening
                    var star = Path()
                    for k in 0..<16 {
                        let r = k % 2 == 0 ? cell * 0.42 : cell * 0.2
                        let a = Double(k) / 16 * 2 * .pi
                        let pt = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
                        if k == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
                    }
                    star.closeSubpath()
                    holes.addPath(star)
                    x += cell
                }
                y += cell
            }
            solid.addPath(holes)
            g.fill(solid, with: .color(stone), style: FillStyle(eoFill: true))
            g.stroke(holes, with: .color(Color(red: 0.6, green: 0.5, blue: 0.38).opacity(0.6)), lineWidth: 1)
        }
        // light shafts once open
        if p > 0.2 {
            for i in 0..<5 {
                var ray = Path(); let x = w * (0.3 + CGFloat(i) * 0.1)
                ray.move(to: CGPoint(x: x, y: 0)); ray.addLine(to: CGPoint(x: x + 40, y: 0)); ray.addLine(to: CGPoint(x: x + 120, y: h)); ray.addLine(to: CGPoint(x: x + 60, y: h)); ray.closeSubpath()
                gc.fill(ray, with: .color(.white.opacity(0.08 * p)))
            }
        }
    }
}
