import SwiftUI
import BodhKit

// Silk Textile, Potter's Wheel, Mango Grove, Conch Shell, Golden Mandala, Kite Festival.
extension RevealArt {

    /// 19. Banarasi-brocade-inspired silk, folded; swiping down lets it fall open and the
    /// gold motifs spread outward.
    static func textile(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.charcoal, BodhColor.indigo)
        let p = s.ease(0, 1)
        let top = h * 0.14
        let height = h * CGFloat(0.12 + 0.62 * p)
        let cloth = CGRect(x: w * 0.1, y: top, width: w * 0.8, height: height)
        var g = gc; g.clip(to: Path(cloth))
        g.fill(Path(cloth), with: .color(BodhColor.maroon))
        // butis (small motifs) on a staggered grid
        var row = 0
        for y in stride(from: cloth.minY + 24, to: cloth.maxY, by: 40) {
            for x in stride(from: cloth.minX + (row % 2 == 0 ? 20 : 44), to: cloth.maxX, by: 48) {
                let c = CGPoint(x: x, y: y)
                g.fill(petal(base: c, angle: -.pi / 2 - 0.4, length: 16, width: 6), with: .color(BodhColor.gold.opacity(0.85)))
                g.fill(circle(CGPoint(x: c.x + 3, y: c.y + 2), 3), with: .color(BodhColor.gold))
            }
            row += 1
        }
        // folds: horizontal shading bands that relax as it opens
        let folds = 6
        for i in 0..<folds {
            let y = cloth.minY + cloth.height * CGFloat(i) / CGFloat(folds)
            g.fill(Path(CGRect(x: cloth.minX, y: y, width: cloth.width, height: cloth.height / CGFloat(folds) * 0.4)), with: .color(.black.opacity(0.28 * (1 - p))))
        }
        // zari borders
        for x in [cloth.minX + 10, cloth.maxX - 22] {
            g.fill(Path(CGRect(x: x, y: cloth.minY, width: 12, height: cloth.height)), with: .color(BodhColor.gold.opacity(0.85)))
            for y in stride(from: cloth.minY, to: cloth.maxY, by: 10) { g.fill(circle(CGPoint(x: x + 6, y: y), 2), with: .color(BodhColor.maroon)) }
        }
        // rod it hangs from
        gc.fill(Path(roundedRect: CGRect(x: w * 0.06, y: top - 10, width: w * 0.88, height: 12), cornerRadius: 6), with: .color(BodhColor.goldDeep))
        // fringe at the bottom edge
        for x in stride(from: cloth.minX, to: cloth.maxX, by: 6) {
            var f = Path(); f.move(to: CGPoint(x: x, y: cloth.maxY)); f.addLine(to: CGPoint(x: x + CGFloat(s.sway(2, 1.5)), y: cloth.maxY + 12))
            gc.stroke(f, with: .color(BodhColor.gold), lineWidth: 1)
        }
    }

    /// 20. A potter's wheel; turning it shapes the vessel and paints its bands.
    static func potter(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.sandstone, Color(red: 0.55, green: 0.38, blue: 0.25))
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.62)
        let spin = p * 8 * .pi + s.time * (0.5 + 3 * p)
        // wheel
        gc.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.36, y: c.y - 16, width: w * 0.72, height: 48)), with: .color(Color(red: 0.35, green: 0.25, blue: 0.18)))
        gc.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.34, y: c.y - 22, width: w * 0.68, height: 44)), with: .color(Color(red: 0.5, green: 0.36, blue: 0.24)))
        for k in 0..<10 {
            let a = Double(k) / 10 * 2 * .pi + spin
            gc.fill(circle(CGPoint(x: c.x + CGFloat(cos(a)) * w * 0.3, y: c.y + CGFloat(sin(a)) * 16), 2.5), with: .color(BodhColor.ivory.opacity(0.5)))
        }
        // the vessel grows taller and more shapely
        let vh = w * CGFloat(0.22 + 0.22 * p), vw = w * 0.2
        var pot = Path()
        let base = CGPoint(x: c.x, y: c.y - 10)
        pot.move(to: CGPoint(x: base.x - vw * 0.5, y: base.y))
        pot.addCurve(to: CGPoint(x: base.x - vw * 0.3, y: base.y - vh), control1: CGPoint(x: base.x - vw * 1.25, y: base.y - vh * 0.35), control2: CGPoint(x: base.x - vw * 0.15, y: base.y - vh * 0.75))
        pot.addLine(to: CGPoint(x: base.x - vw * 0.42, y: base.y - vh - 8))
        pot.addLine(to: CGPoint(x: base.x + vw * 0.42, y: base.y - vh - 8))
        pot.addLine(to: CGPoint(x: base.x + vw * 0.3, y: base.y - vh))
        pot.addCurve(to: CGPoint(x: base.x + vw * 0.5, y: base.y), control1: CGPoint(x: base.x + vw * 0.15, y: base.y - vh * 0.75), control2: CGPoint(x: base.x + vw * 1.25, y: base.y - vh * 0.35))
        pot.closeSubpath()
        gc.fill(pot, with: .linearGradient(Gradient(colors: [Color(red: 0.62, green: 0.3, blue: 0.18), BodhColor.terracotta, Color(red: 0.55, green: 0.26, blue: 0.15)]), startPoint: CGPoint(x: base.x - vw, y: 0), endPoint: CGPoint(x: base.x + vw, y: 0)))
        var g = gc; g.clip(to: pot)
        for band in 0..<Int(4 * p + 0.5) {
            let y = base.y - vh * CGFloat(0.25 + Double(band) * 0.17)
            g.fill(Path(CGRect(x: base.x - vw * 1.3, y: y, width: vw * 2.6, height: 5)), with: .color(band % 2 == 0 ? BodhColor.ivory : BodhColor.charcoal))
            for k in 0..<12 { // painted dots travel with the spin
                let x = base.x + CGFloat(sin(Double(k) / 12 * 2 * .pi + spin)) * vw
                g.fill(circle(CGPoint(x: x, y: y - 8), 2), with: .color(BodhColor.ivory.opacity(0.8)))
            }
        }
    }

    /// 21. A mango grove in layered botanical style; each tap parts another cluster of leaves.
    static func mangoGrove(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.93, green: 0.88, blue: 0.7), Color(red: 0.75, green: 0.8, blue: 0.55))
        let p = s.progress
        glow(gc, at: CGPoint(x: w / 2, y: h * 0.45), radius: w * 0.5, color: .white, opacity: 0.6)
        var rng = SplitMix64(seed: 21)
        let groups = 4
        for gi in 0..<groups {
            let away = s.ease(Double(gi) / Double(groups), Double(gi + 1) / Double(groups))
            let dir = CGPoint(x: gi % 2 == 0 ? -1 : 1, y: gi < 2 ? -1 : 1)
            for _ in 0..<16 {
                let bx = w / 2 + (CGFloat(rng.next() % 1000) / 1000 - 0.5) * w * 0.9
                let by = h * 0.45 + (CGFloat(rng.next() % 1000) / 1000 - 0.5) * h * 0.5
                let base = CGPoint(x: bx + dir.x * CGFloat(away) * w * 0.7, y: by + dir.y * CGFloat(away) * h * 0.4)
                let a = Double(rng.next() % 6283) / 1000
                leaf(gc, base: base, angle: a + s.sway(1.3, 0.05), length: w * 0.2, width: w * 0.05,
                     fill: gi % 2 == 0 ? Color(red: 0.18, green: 0.42, blue: 0.22) : Color(red: 0.28, green: 0.52, blue: 0.26), vein: BodhColor.ivory.opacity(0.4))
                if rng.next() % 5 == 0 {
                    gc.fill(Path(ellipseIn: CGRect(x: base.x - 10, y: base.y, width: 20, height: 28)), with: .linearGradient(Gradient(colors: [BodhColor.saffron, Color(red: 0.55, green: 0.65, blue: 0.2)]), startPoint: base, endPoint: CGPoint(x: base.x, y: base.y + 28)))
                }
            }
        }
        _ = p
    }

    /// 22. A conch shell drawn as a logarithmic spiral; tracing it sends waves outward.
    static func conch(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.peacock, BodhColor.indigo)
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.45)
        for i in 0..<8 { // waves
            let r = w * (0.2 + CGFloat(i) * 0.08) * CGFloat(0.3 + 0.9 * p) + CGFloat(s.sway(1, 4))
            gc.stroke(circle(c, r), with: .color(BodhColor.ivory.opacity(0.18 * p * Double(8 - i) / 8)), lineWidth: 2)
        }
        var shell = Path()
        let turns = 3.2
        for k in 0...200 {
            let t = Double(k) / 200 * turns * 2 * .pi
            let r = w * 0.012 * CGFloat(exp(0.19 * t))
            let pt = CGPoint(x: c.x + CGFloat(cos(t)) * r, y: c.y + CGFloat(sin(t)) * r)
            if k == 0 { shell.move(to: pt) } else { shell.addLine(to: pt) }
        }
        var body = Path(ellipseIn: CGRect(x: c.x - w * 0.2, y: c.y - w * 0.28, width: w * 0.4, height: w * 0.52))
        body = body.applying(CGAffineTransform(translationX: -c.x, y: -c.y).concatenating(CGAffineTransform(rotationAngle: -0.5)).concatenating(CGAffineTransform(translationX: c.x, y: c.y)))
        gc.fill(body, with: .linearGradient(Gradient(colors: [BodhColor.ivory, Color(red: 0.92, green: 0.82, blue: 0.75)]), startPoint: CGPoint(x: c.x - w * 0.2, y: c.y), endPoint: CGPoint(x: c.x + w * 0.2, y: c.y)))
        gc.stroke(shell, with: .color(BodhColor.goldDeep), lineWidth: 2)
        gc.stroke(shell.trimmedPath(from: 0, to: p), with: .color(BodhColor.gold), lineWidth: 4)
        for i in 0..<6 { gc.fill(circle(CGPoint(x: c.x + w * 0.12, y: c.y - w * 0.18 + CGFloat(i) * w * 0.07), 3), with: .color(BodhColor.gold.opacity(0.7))) }
    }

    /// 23. Three geometric rings; turning brings the outer ring into alignment (it snaps when
    /// close) and the centre opens.
    static func mandala(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.forestDeep, BodhColor.charcoal)
        let p = s.ease(0, 1)
        let c = CGPoint(x: w / 2, y: h * 0.45)
        let misalign = (1 - (p > 0.85 ? 1 : p)) * 0.6
        for ring in 0..<3 {
            let r = w * (0.4 - CGFloat(ring) * 0.11)
            let n = 24 - ring * 6
            let rot = (ring == 0 ? misalign : ring == 1 ? -misalign * 0.6 : misalign * 0.3) + s.time * 0.05 * Double(ring % 2 == 0 ? 1 : -1)
            gc.stroke(circle(c, r), with: .color(BodhColor.gold.opacity(0.6)), lineWidth: 1.5)
            for i in 0..<n {
                let a = Double(i) / Double(n) * 2 * .pi + rot
                let base = CGPoint(x: c.x + CGFloat(cos(a)) * (r - w * 0.09), y: c.y + CGFloat(sin(a)) * (r - w * 0.09))
                gc.fill(petal(base: base, angle: a, length: w * 0.085, width: w * 0.02), with: .color(ring == 1 ? BodhColor.maroon : BodhColor.gold.opacity(0.85)))
            }
            dottedRing(gc, center: c, radius: r + 6, count: n * 2, dot: 1.6, color: BodhColor.ivory.opacity(0.5), phase: rot)
        }
        // alignment marks
        var mark = Path(); mark.move(to: CGPoint(x: c.x, y: c.y - w * 0.45)); mark.addLine(to: CGPoint(x: c.x, y: c.y - w * 0.41))
        gc.stroke(mark, with: .color(BodhColor.ivory), lineWidth: 3)
        let open = CGFloat(s.ease(0.8, 1))
        gc.fill(circle(c, w * 0.06 + open * w * 0.12), with: .color(BodhColor.ivory.opacity(0.15 + 0.6 * Double(open))))
        glow(gc, at: c, radius: w * 0.5 * open, color: BodhColor.gold, opacity: 0.5 * Double(open))
    }

    /// 24. Uttarayan-style kite: dragging up flies it high; its tail ribbons trail behind.
    static func kite(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.55, green: 0.78, blue: 0.95), Color(red: 0.98, green: 0.9, blue: 0.75))
        let p = s.ease(0, 1)
        for i in 0..<4 { // clouds
            let x = (w * CGFloat(i) / 3 + CGFloat(s.time * 8)).truncatingRemainder(dividingBy: w + 80) - 40
            for k in 0..<3 { gc.fill(circle(CGPoint(x: x + CGFloat(k) * 20, y: h * 0.2 + CGFloat(i % 2) * 70), 22), with: .color(.white.opacity(0.75))) }
        }
        // rooftops of a city
        var roofs = Path(); roofs.move(to: CGPoint(x: 0, y: h))
        for i in 0..<8 { let x = w * CGFloat(i) / 8; roofs.addLine(to: CGPoint(x: x, y: h * (0.82 + CGFloat(i % 3) * 0.03))); roofs.addLine(to: CGPoint(x: x + w / 8, y: h * (0.82 + CGFloat(i % 3) * 0.03))) }
        roofs.addLine(to: CGPoint(x: w, y: h)); roofs.closeSubpath()
        gc.fill(roofs, with: .color(BodhColor.terracotta.opacity(0.85)))
        let k = CGPoint(x: w * 0.5 + CGFloat(s.sway(0.9, 14)), y: lerp(h * 0.7, h * 0.16, p))
        var string = Path(); string.move(to: CGPoint(x: w * 0.3, y: h)); string.addQuadCurve(to: k, control: CGPoint(x: w * 0.35, y: h * 0.6))
        gc.stroke(string, with: .color(BodhColor.ink.opacity(0.5)), lineWidth: 1)
        // tail
        var tail = Path(); tail.move(to: CGPoint(x: k.x, y: k.y + 40))
        for i in 1...12 { tail.addLine(to: CGPoint(x: k.x + CGFloat(sin(Double(i) * 0.7 + s.time * 3)) * 14, y: k.y + 40 + CGFloat(i) * (8 + 10 * CGFloat(p)))) }
        gc.stroke(tail, with: .color(BodhColor.maroon), lineWidth: 3)
        for i in 1...4 {
            let y = k.y + 40 + CGFloat(i * 3) * (8 + 10 * CGFloat(p))
            gc.fill(petal(base: CGPoint(x: k.x, y: y), angle: 0.4, length: 14, width: 5), with: .color(BodhColor.gold))
            gc.fill(petal(base: CGPoint(x: k.x, y: y), angle: .pi - 0.4, length: 14, width: 5), with: .color(BodhColor.gold))
        }
        // kite body
        var body = Path()
        body.move(to: CGPoint(x: k.x, y: k.y - 50)); body.addLine(to: CGPoint(x: k.x + 42, y: k.y)); body.addLine(to: CGPoint(x: k.x, y: k.y + 40)); body.addLine(to: CGPoint(x: k.x - 42, y: k.y)); body.closeSubpath()
        gc.fill(body, with: .color(Color(red: 0.86, green: 0.2, blue: 0.35)))
        var half = Path(); half.move(to: CGPoint(x: k.x, y: k.y - 50)); half.addLine(to: CGPoint(x: k.x + 42, y: k.y)); half.addLine(to: CGPoint(x: k.x, y: k.y + 40)); half.closeSubpath()
        gc.fill(half, with: .color(BodhColor.saffron))
        gc.fill(circle(k, 9), with: .color(BodhColor.indigo))
        var spars = Path(); spars.move(to: CGPoint(x: k.x, y: k.y - 50)); spars.addLine(to: CGPoint(x: k.x, y: k.y + 40)); spars.move(to: CGPoint(x: k.x - 42, y: k.y)); spars.addQuadCurve(to: CGPoint(x: k.x + 42, y: k.y), control: CGPoint(x: k.x, y: k.y - 26))
        gc.stroke(spars, with: .color(BodhColor.ink.opacity(0.6)), lineWidth: 1.2)
    }
}
