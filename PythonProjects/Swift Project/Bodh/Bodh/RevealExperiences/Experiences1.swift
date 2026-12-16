import SwiftUI
import BodhKit

// Royal Elephant, Banana Leaf, Dancing Peacock, Royal Wisdom Pack, Blooming Lotus, Flute of Wisdom.
extension RevealArt {

    /// 1. Kerala-mural-inspired elephant with a gold forehead ornament. Swiping up raises the
    /// trunk; water arcs out of it and curls into ornamental spirals.
    static func elephant(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.maroon, BodhColor.forestDeep)
        border(gc, size, color: BodhColor.gold)
        let p = s.ease(0, 1)
        let cx = w * 0.56, cy = h * 0.55
        let body = BodhColor.sandstone.opacity(0.92)
        // legs
        for (i, x) in [-0.2, -0.05, 0.12, 0.24].enumerated() {
            let r = CGRect(x: cx + w * CGFloat(x) - w * 0.045, y: cy + w * 0.06, width: w * 0.09, height: w * 0.26)
            gc.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(body.opacity(i % 2 == 0 ? 1 : 0.85)))
        }
        gc.fill(Path(ellipseIn: CGRect(x: cx - w * 0.28, y: cy - w * 0.2, width: w * 0.58, height: w * 0.34)), with: .color(body))
        // caparison
        var cloth = Path(); cloth.addRoundedRect(in: CGRect(x: cx - w * 0.12, y: cy - w * 0.17, width: w * 0.3, height: w * 0.2), cornerSize: CGSize(width: 12, height: 12))
        gc.fill(cloth, with: .color(BodhColor.maroon))
        gc.stroke(cloth, with: .color(BodhColor.gold), lineWidth: 2)
        for i in 0..<6 { gc.fill(circle(CGPoint(x: cx - w * 0.09 + CGFloat(i) * w * 0.048, y: cy + w * 0.02), 3), with: .color(BodhColor.gold)) }
        // head and ear
        let head = CGPoint(x: cx - w * 0.27, y: cy - w * 0.12)
        gc.fill(Path(ellipseIn: CGRect(x: head.x - w * 0.02, y: head.y - w * 0.1, width: w * 0.2, height: w * 0.24)), with: .color(body.opacity(0.8)))
        gc.fill(circle(head, w * 0.13), with: .color(body))
        // forehead ornament (nettipattam)
        var orn = Path()
        orn.move(to: CGPoint(x: head.x - w * 0.07, y: head.y - w * 0.09))
        orn.addLine(to: CGPoint(x: head.x + w * 0.05, y: head.y - w * 0.09))
        orn.addLine(to: CGPoint(x: head.x - w * 0.01, y: head.y + w * 0.07))
        orn.closeSubpath()
        gc.fill(orn, with: .color(BodhColor.gold))
        for i in 0..<4 { gc.fill(circle(CGPoint(x: head.x - w * 0.01, y: head.y - w * 0.06 + CGFloat(i) * w * 0.03), 2.5), with: .color(BodhColor.maroon)) }
        gc.fill(circle(CGPoint(x: head.x - w * 0.07, y: head.y - w * 0.01), 3), with: .color(BodhColor.ink))
        // trunk: hangs down, rises with progress
        let root = CGPoint(x: head.x - w * 0.08, y: head.y + w * 0.06)
        let tipDown = CGPoint(x: head.x - w * 0.16, y: head.y + w * 0.36)
        let tipUp = CGPoint(x: head.x - w * 0.2, y: head.y - w * 0.36)
        let tip = lerp(tipDown, tipUp, p)
        var trunk = Path(); trunk.move(to: root)
        trunk.addQuadCurve(to: tip, control: lerp(CGPoint(x: root.x - w * 0.12, y: root.y + w * 0.12), CGPoint(x: root.x - w * 0.22, y: root.y), p))
        gc.stroke(trunk, with: .color(body), style: StrokeStyle(lineWidth: w * 0.055, lineCap: .round))
        // tusk
        var tusk = Path(); tusk.move(to: CGPoint(x: head.x - w * 0.04, y: head.y + w * 0.08))
        tusk.addQuadCurve(to: CGPoint(x: head.x - w * 0.15, y: head.y + w * 0.12), control: CGPoint(x: head.x - w * 0.08, y: head.y + w * 0.15))
        gc.stroke(tusk, with: .color(BodhColor.ivory), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        // water: arcs from the trunk tip curling into spirals
        guard p > 0.15 else { return }
        let n = Int(60 * p * s.intensity)
        for i in 0..<n {
            let k = Double(i) / 60
            let a = k * 9 + s.time * 0.8
            let rad = CGFloat(12 + k * 120)
            let c = CGPoint(x: tip.x + w * 0.25 * CGFloat(k) * 1.6, y: tip.y - CGFloat(k) * h * 0.08)
            let pt = CGPoint(x: c.x + cos(CGFloat(a)) * rad * 0.35, y: c.y + sin(CGFloat(a)) * rad * 0.35)
            gc.fill(circle(pt, CGFloat(2 + 2 * (1 - k))), with: .color(BodhColor.ivory.opacity(0.35 + 0.5 * (1 - k))))
        }
        glow(gc, at: CGPoint(x: w * 0.5, y: h * 0.32), radius: w * 0.5 * CGFloat(p), color: BodhColor.gold, opacity: 0.25 * p)
    }

    /// 2. A folded banana leaf that unfolds sideways; its veins catch the light.
    static func bananaLeaf(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.forestDeep, BodhColor.forest)
        let p = s.ease(0, 1)
        var g = gc
        g.translateBy(x: w / 2, y: h * 0.47)
        g.rotate(by: .degrees(-8 + 8 * p + s.sway(0.7, 1.5)))
        let lw = w * 0.42 * CGFloat(0.18 + 0.82 * p), lh = h * 0.36
        // shadow
        g.fill(Path(ellipseIn: CGRect(x: -lw + 10, y: -lh + 14, width: 2 * lw, height: 2 * lh)), with: .color(.black.opacity(0.25)))
        let leaf = Path(ellipseIn: CGRect(x: -lw, y: -lh, width: 2 * lw, height: 2 * lh))
        g.fill(leaf, with: .linearGradient(Gradient(colors: [Color(red: 0.28, green: 0.55, blue: 0.3), Color(red: 0.16, green: 0.42, blue: 0.24)]),
                                            startPoint: CGPoint(x: -lw, y: 0), endPoint: CGPoint(x: lw, y: 0)))
        // folded half darker until opened
        g.fill(Path(CGRect(x: 0, y: -lh, width: lw, height: 2 * lh)).intersection(leaf), with: .color(.black.opacity(0.25 * (1 - p))))
        var rib = Path(); rib.move(to: CGPoint(x: 0, y: -lh - 20)); rib.addLine(to: CGPoint(x: 0, y: lh))
        g.stroke(rib, with: .color(Color(red: 0.75, green: 0.8, blue: 0.5)), lineWidth: 4)
        for i in stride(from: -lh + 20, to: lh, by: 14) {
            var v = Path(); v.move(to: CGPoint(x: 0, y: i))
            v.addLine(to: CGPoint(x: -lw * 0.95, y: i - 18)); v.move(to: CGPoint(x: 0, y: i)); v.addLine(to: CGPoint(x: lw * 0.95, y: i - 18))
            g.stroke(v, with: .color(.white.opacity(0.08 + 0.1 * p)), lineWidth: 1)
        }
        if p > 0.5 { glow(gc, at: CGPoint(x: w / 2, y: h * 0.47), radius: w * 0.35, color: BodhColor.ivory, opacity: 0.18 * (p - 0.5) * 2) }
    }

    /// 3. Mughal-miniature-style peacock whose tail fans open into a frame.
    static func peacock(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.indigo, BodhColor.forestDeep)
        border(gc, size, color: BodhColor.gold)
        let p = s.ease(0, 1)
        let base = CGPoint(x: w / 2, y: h * 0.62)
        let feathers = 21
        let spread = (0.18 + 0.82 * p) * Double.pi * 0.95
        for i in 0..<feathers {
            let k = Double(i) / Double(feathers - 1) - 0.5
            let a = -Double.pi / 2 + k * spread + s.sway(1.1, 0.015) + (1 - p) * 0.9
            let len = w * (0.34 + 0.14 * CGFloat(p)) * CGFloat(1 - abs(k) * 0.25)
            let tip = CGPoint(x: base.x + CGFloat(cos(a)) * len, y: base.y + CGFloat(sin(a)) * len)
            var quill = Path(); quill.move(to: base); quill.addLine(to: tip)
            gc.stroke(quill, with: .color(BodhColor.gold.opacity(0.5)), lineWidth: 1)
            gc.fill(petal(base: lerp(base, tip, 0.55), angle: a, length: len * 0.5, width: w * 0.035), with: .color(BodhColor.peacock.opacity(0.85)))
            let eye = lerp(base, tip, 0.9)
            gc.fill(circle(eye, w * 0.03), with: .color(BodhColor.gold))
            gc.fill(circle(eye, w * 0.02), with: .color(BodhColor.peacock))
            gc.fill(circle(eye, w * 0.01), with: .color(BodhColor.indigo))
        }
        // body, neck, head, crest
        gc.fill(Path(ellipseIn: CGRect(x: base.x - w * 0.06, y: base.y - w * 0.12, width: w * 0.12, height: w * 0.2)), with: .color(Color(red: 0.12, green: 0.3, blue: 0.62)))
        var neck = Path(); neck.move(to: CGPoint(x: base.x, y: base.y - w * 0.08))
        neck.addQuadCurve(to: CGPoint(x: base.x + w * 0.02, y: base.y - w * 0.24), control: CGPoint(x: base.x - w * 0.06, y: base.y - w * 0.16))
        gc.stroke(neck, with: .color(Color(red: 0.12, green: 0.3, blue: 0.62)), style: StrokeStyle(lineWidth: w * 0.035, lineCap: .round))
        let headC = CGPoint(x: base.x + w * 0.025, y: base.y - w * 0.25)
        gc.fill(circle(headC, w * 0.025), with: .color(Color(red: 0.12, green: 0.3, blue: 0.62)))
        for i in -1...1 {
            let top = CGPoint(x: headC.x + CGFloat(i) * 6, y: headC.y - w * 0.06)
            var c = Path(); c.move(to: headC); c.addLine(to: top)
            gc.stroke(c, with: .color(BodhColor.gold), lineWidth: 1)
            gc.fill(circle(top, 3), with: .color(BodhColor.gold))
        }
        gc.fill(circle(CGPoint(x: headC.x + 4, y: headC.y - 2), 2), with: .color(.white))
    }

    /// 4. A fictional block-printed wisdom packet (not a sacred object, no existing branding).
    /// Swiping across tears the top strip away and a card rises out.
    static func wisdomPack(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, BodhColor.charcoal, BodhColor.indigo)
        let p = s.ease(0, 1)
        let rect = CGRect(x: w * 0.16, y: h * 0.2 + CGFloat(p) * h * 0.12, width: w * 0.68, height: h * 0.52)
        let tearY = rect.minY + rect.height * 0.14
        // card rising
        let cardRect = CGRect(x: rect.minX + 14, y: tearY + 10 - CGFloat(s.ease(0.35, 1)) * h * 0.22, width: rect.width - 28, height: rect.height * 0.75)
        gc.fill(Path(roundedRect: cardRect, cornerRadius: 12), with: .color(BodhColor.ivory))
        gc.stroke(Path(roundedRect: cardRect.insetBy(dx: 6, dy: 6), cornerRadius: 8), with: .color(BodhColor.goldDeep), lineWidth: 1.5)
        dottedRing(gc, center: CGPoint(x: cardRect.midX, y: cardRect.minY + 60), radius: 26, count: 16, dot: 2, color: BodhColor.goldDeep)
        // packet body (below the tear)
        let bodyRect = CGRect(x: rect.minX, y: tearY, width: rect.width, height: rect.maxY - tearY)
        var g = gc
        g.clip(to: Path(roundedRect: bodyRect, cornerRadius: 10))
        g.fill(Path(bodyRect), with: .color(BodhColor.maroon))
        for row in 0..<12 {
            for col in 0..<6 {
                let c = CGPoint(x: bodyRect.minX + CGFloat(col) * bodyRect.width / 5.5 + (row % 2 == 0 ? 0 : 18), y: bodyRect.minY + CGFloat(row) * 34 + 20)
                g.fill(petal(base: c, angle: -.pi / 3, length: 16, width: 6), with: .color(BodhColor.gold.opacity(0.55)))
                g.fill(circle(c, 2.5), with: .color(BodhColor.saffron))
            }
        }
        gc.stroke(Path(roundedRect: bodyRect.insetBy(dx: 8, dy: 8), cornerRadius: 6), with: .color(BodhColor.gold.opacity(0.8)), lineWidth: 1.5)
        // the strip tears off to the right and up
        let tp = s.ease(0, 0.6)
        var strip = gc
        strip.translateBy(x: rect.maxX, y: tearY)
        strip.rotate(by: .radians(-0.5 * tp))
        strip.translateBy(x: -rect.width * (1 - CGFloat(tp) * 0.1) + CGFloat(tp) * w * 0.4, y: -CGFloat(tp) * h * 0.18)
        let sr = CGRect(x: 0, y: -rect.height * 0.14, width: rect.width, height: rect.height * 0.14)
        strip.fill(Path(roundedRect: sr, cornerRadius: 8), with: .color(BodhColor.maroon))
        strip.stroke(Path(roundedRect: sr.insetBy(dx: 6, dy: 6), cornerRadius: 4), with: .color(BodhColor.gold), lineWidth: 1)
        var perf = Path(); perf.move(to: CGPoint(x: 0, y: 0)); perf.addLine(to: CGPoint(x: rect.width, y: 0))
        strip.stroke(perf, with: .color(BodhColor.gold), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
        if p > 0.4 { glow(gc, at: CGPoint(x: cardRect.midX, y: tearY), radius: w * 0.4, color: BodhColor.gold, opacity: 0.3 * p) }
    }

    /// 5. Pichwai-inspired lotus pond. Holding opens the bud layer by layer.
    static func lotus(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.06, green: 0.16, blue: 0.2), BodhColor.forestDeep)
        let p = s.ease(0, 1)
        // pads and ripples
        for (i, c) in [(0.18, 0.78), (0.82, 0.7), (0.3, 0.9), (0.72, 0.9)].enumerated() {
            let pc = CGPoint(x: w * c.0, y: h * c.1)
            var pad = Path(); pad.addArc(center: pc, radius: w * 0.11, startAngle: .degrees(20 + Double(i) * 40), endAngle: .degrees(360 + Double(i) * 40), clockwise: false); pad.addLine(to: pc)
            gc.fill(pad, with: .color(Color(red: 0.2, green: 0.45, blue: 0.3)))
        }
        for r in 0..<3 {
            let rr = w * (0.18 + 0.1 * CGFloat(r)) + CGFloat(s.sway(0.8, 4))
            gc.stroke(Path(ellipseIn: CGRect(x: w / 2 - rr, y: h * 0.6 - rr * 0.18, width: rr * 2, height: rr * 0.36)), with: .color(BodhColor.ivory.opacity(0.12)), lineWidth: 1)
        }
        var stem = Path(); stem.move(to: CGPoint(x: w / 2, y: h * 0.6)); stem.addLine(to: CGPoint(x: w / 2, y: h * 0.5))
        gc.stroke(stem, with: .color(Color(red: 0.3, green: 0.5, blue: 0.3)), lineWidth: 5)
        let c = CGPoint(x: w / 2, y: h * 0.5)
        let pink = Color(red: 0.95, green: 0.72, blue: 0.75), pale = BodhColor.ivory
        for layer in 0..<3 {
            let lp = s.ease(Double(layer) * 0.2, 0.6 + Double(layer) * 0.2)
            let n = 5 + layer * 2
            let spread = 0.25 + lp * (1.15 - Double(layer) * 0.15)
            for i in 0..<n {
                let k = Double(i) / Double(n - 1) - 0.5
                let a = -Double.pi / 2 + k * spread * 2.2
                gc.fill(petal(base: c, angle: a, length: w * (0.22 - CGFloat(layer) * 0.04), width: w * 0.05),
                        with: .linearGradient(Gradient(colors: [pale, pink]), startPoint: c, endPoint: CGPoint(x: c.x, y: c.y - w * 0.2)))
            }
        }
        if p > 0.3 { glow(gc, at: CGPoint(x: c.x, y: c.y - w * 0.08), radius: w * 0.3, color: BodhColor.gold, opacity: 0.5 * p) }
    }

    /// 6. Pahari-style evening with a bansuri; tracing along it sends waves of music across the sky.
    static func flute(_ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        let w = size.width, h = size.height
        background(gc, size, Color(red: 0.95, green: 0.78, blue: 0.62), BodhColor.terracotta)
        let p = s.ease(0, 1)
        // distant hills
        var hills = Path(); hills.move(to: CGPoint(x: 0, y: h * 0.72))
        for i in 0...6 { hills.addQuadCurve(to: CGPoint(x: w * CGFloat(i + 1) / 6, y: h * 0.72), control: CGPoint(x: w * (CGFloat(i) + 0.5) / 6, y: h * 0.64)) }
        hills.addLine(to: CGPoint(x: w, y: h)); hills.addLine(to: CGPoint(x: 0, y: h))
        gc.fill(hills, with: .color(BodhColor.forest.opacity(0.85)))
        // the flute
        let y = h * 0.5
        let fl = CGRect(x: w * 0.1, y: y - 8, width: w * 0.8, height: 16)
        gc.fill(Path(roundedRect: fl, cornerRadius: 8), with: .linearGradient(Gradient(colors: [Color(red: 0.72, green: 0.55, blue: 0.3), Color(red: 0.55, green: 0.38, blue: 0.2)]), startPoint: CGPoint(x: 0, y: y - 8), endPoint: CGPoint(x: 0, y: y + 8)))
        for i in 0..<7 { gc.fill(circle(CGPoint(x: fl.minX + fl.width * (0.35 + CGFloat(i) * 0.08), y: y), 3.2), with: .color(BodhColor.ink)) }
        for x in [fl.minX + 20, fl.maxX - 30] { gc.fill(Path(CGRect(x: x, y: fl.minY, width: 6, height: fl.height)), with: .color(BodhColor.maroon)) }
        // waves of music reach as far as the person has traced
        let reach = w * CGFloat(p)
        for band in 0..<4 {
            var wave = Path()
            let off = CGFloat(band) * 22 + 30
            for x in stride(from: CGFloat(0), through: reach, by: 4) {
                let yy = y - off - CGFloat(sin(Double(x) / 30 + s.time * 2 + Double(band))) * 10
                if x == 0 { wave.move(to: CGPoint(x: x, y: yy)) } else { wave.addLine(to: CGPoint(x: x, y: yy)) }
            }
            gc.stroke(wave, with: .color(BodhColor.ivory.opacity(0.55 - Double(band) * 0.1)), lineWidth: 2)
        }
        for i in 0..<Int(10 * p) {
            let x = CGFloat(i) / 10 * reach + 20
            gc.fill(circle(CGPoint(x: x, y: y - 120 - CGFloat(sin(Double(i) + s.time)) * 20), 4), with: .color(BodhColor.gold))
        }
    }
}
