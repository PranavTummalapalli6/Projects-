import SwiftUI
import BodhKit

/// Everything an experience needs to draw one frame.
struct ArtState {
    var progress: Double        // 0 = untouched, 1 = fully revealed
    var time: Double            // seconds since the stage appeared (0 when Reduce Motion is on)
    var revealTime: Double      // seconds since the reveal began, -1 before
    var tilt: CGVector
    var touch: CGPoint?
    var reduceMotion: Bool
    var intensity: Double       // 1 normal, 0.5 reduced

    /// Gentle idle motion, frozen under Reduce Motion.
    func sway(_ speed: Double = 1, _ amount: Double = 1) -> Double { reduceMotion ? 0 : sin(time * speed) * amount }
    func ease(_ from: Double, _ to: Double) -> Double { RevealArt.smooth(((progress - from) / (to - from)).clamped(0, 1)) }
}

/// Procedural artwork for the drawn reveals, and the unveiling of the owner's still paintings. Original drawings: no scraped or third-party art.
/// Each is a restrained, stylised reading of a tradition (see ART_ASSET_MANIFEST.md); all are
/// placeholders until commissioned illustration replaces them.
enum RevealArt {
    static func draw(_ kind: RevealKind, in gc: GraphicsContext, size: CGSize, state s: ArtState) {
        // A reveal with a still painting is drawn from it (the stepwell's drawing is kept below
        // for when the asset is missing).
        if RevealStillRegistry.spec(for: kind) != nil, UIImage(named: "Backdrop_\(kind.rawValue)") != nil {
            painting(kind, gc, size, s)
            return
        }
        switch kind {
        case .royalElephant: elephant(gc, size, s)
        case .bananaLeaf: bananaLeaf(gc, size, s)
        case .dancingPeacock: peacock(gc, size, s)
        case .wisdomPack: wisdomPack(gc, size, s)
        case .bloomingLotus: lotus(gc, size, s)
        case .flute: flute(gc, size, s)
        case .bengalTiger: tiger(gc, size, s)
        case .pichwaiCow: cow(gc, size, s)
        case .floatingDiya: diya(gc, size, s)
        case .rangoli: rangoli(gc, size, s)
        case .palmLeafManuscript: manuscript(gc, size, s)
        case .monsoon: monsoon(gc, size, s)
        case .himalayanSunrise: sunrise(gc, size, s)
        case .templeDoors: doors(gc, size, s)
        case .stepwell: stepwell(gc, size, s)
        case .banyanTree: banyan(gc, size, s)
        case .riverJourney: river(gc, size, s)
        case .jaliWindow: jali(gc, size, s)
        case .silkTextile: textile(gc, size, s)
        case .pottersWheel: potter(gc, size, s)
        case .mangoGrove: mangoGrove(gc, size, s)
        case .conchShell: conch(gc, size, s)
        case .goldenMandala: mandala(gc, size, s)
        case .indianKite: kite(gc, size, s)
        case .trishul, .shieldAndSword, .gada, .bowAndArrow, .fishTarget, .madhubaniFish,
             .turtle, .veena, .warliVillage, .riverCrocodile, .spottedDeer, .fullMoon, .risingSun:
            // Their paintings are bundled; this only runs if one is missing.
            background(gc, size, BodhColor.forest, BodhColor.ink)
            border(gc, size, color: BodhColor.gold)
        }
    }

    /// Unveils a still painting: it starts dark and slightly zoomed, the gesture opens a lit
    /// window in the direction it moves (up, down, across or outward from the centre) with a
    /// gold edge, and the reveal settles the whole painting into place.
    static func painting(_ kind: RevealKind, _ gc: GraphicsContext, _ size: CGSize, _ s: ArtState) {
        guard let spec = RevealStillRegistry.spec(for: kind) else { return }
        let p = s.progress.clamped(0, 1)
        let f = spec.frame(inWidth: size.width, height: size.height)
        let zoom = 1.06 - 0.06 * smooth(p) + s.sway(0.35, 0.004)
        let rect = CGRect(x: f.x - f.width * (zoom - 1) / 2, y: f.y - f.height * (zoom - 1) / 2,
                          width: f.width * zoom, height: f.height * zoom)
        gc.draw(gc.resolve(Image("Backdrop_\(kind.rawValue)")), in: rect)

        let w = size.width, h = size.height
        let hole: Path
        switch kind.interaction {
        case .dragUp:
            hole = Path(CGRect(x: 0, y: h * (1 - p), width: w, height: h * p))
        case .dragDown:
            hole = Path(CGRect(x: 0, y: 0, width: w, height: h * p))
        case .dragHorizontal, .dragOutward, .pinchOut:
            hole = Path(CGRect(x: w / 2 * (1 - p), y: 0, width: w * p, height: h))
        default:
            let r = hypot(w, h) / 2 * p
            hole = Path(ellipseIn: CGRect(x: w / 2 - r, y: h * 0.5 - r, width: 2 * r, height: 2 * r))
        }
        if p < 1 {
            var veil = Path(CGRect(origin: .zero, size: size))
            veil.addPath(hole)
            gc.fill(veil, with: .color(.black.opacity(0.62)), style: FillStyle(eoFill: true))
            let edge = sin(.pi * p)
            if edge > 0.01 {
                gc.stroke(hole, with: .color(BodhColor.gold.opacity(0.75 * edge)), lineWidth: 3)
                var soft = gc; soft.addFilter(.blur(radius: 10))
                soft.stroke(hole, with: .color(BodhColor.gold.opacity(0.5 * edge)), lineWidth: 14)
            }
        }
    }

    // MARK: Shared helpers

    static func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    static func background(_ gc: GraphicsContext, _ size: CGSize, _ top: Color, _ bottom: Color) {
        gc.fill(Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    }

    static func glow(_ gc: GraphicsContext, at c: CGPoint, radius r: CGFloat, color: Color, opacity: Double) {
        gc.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                with: .radialGradient(Gradient(colors: [color.opacity(opacity), color.opacity(0)]), center: c, startRadius: 0, endRadius: r))
    }

    static func circle(_ c: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }

    /// Almond petal from `base` pointing at angle `a` (radians), length `l`, width `w`.
    static func petal(base: CGPoint, angle a: Double, length l: CGFloat, width w: CGFloat) -> Path {
        var p = Path()
        let tip = CGPoint(x: base.x + CGFloat(cos(a)) * l, y: base.y + CGFloat(sin(a)) * l)
        let n = CGPoint(x: CGFloat(-sin(a)) * w, y: CGFloat(cos(a)) * w)
        let mid = CGPoint(x: base.x + CGFloat(cos(a)) * l * 0.5, y: base.y + CGFloat(sin(a)) * l * 0.5)
        p.move(to: base)
        p.addQuadCurve(to: tip, control: CGPoint(x: mid.x + n.x, y: mid.y + n.y))
        p.addQuadCurve(to: base, control: CGPoint(x: mid.x - n.x, y: mid.y - n.y))
        p.closeSubpath()
        return p
    }

    /// A leaf shape with a midrib, as used in Gond and botanical motifs.
    static func leaf(_ gc: GraphicsContext, base: CGPoint, angle: Double, length: CGFloat, width: CGFloat, fill: Color, vein: Color) {
        let p = petal(base: base, angle: angle, length: length, width: width)
        gc.fill(p, with: .color(fill))
        var rib = Path(); rib.move(to: base)
        rib.addLine(to: CGPoint(x: base.x + CGFloat(cos(angle)) * length * 0.92, y: base.y + CGFloat(sin(angle)) * length * 0.92))
        gc.stroke(rib, with: .color(vein), lineWidth: 1)
    }

    /// Dotted border, a recurring motif in Madhubani and textile borders.
    static func dottedRing(_ gc: GraphicsContext, center c: CGPoint, radius r: CGFloat, count: Int, dot: CGFloat, color: Color, phase: Double = 0) {
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi + phase
            gc.fill(circle(CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r), dot), with: .color(color))
        }
    }

    /// Repeating scalloped border band across the top and bottom of the screen.
    static func border(_ gc: GraphicsContext, _ size: CGSize, color: Color, inset: CGFloat = 18) {
        var p = Path()
        p.addRoundedRect(in: CGRect(x: inset, y: inset + 40, width: size.width - 2 * inset, height: size.height - 2 * inset - 80),
                         cornerSize: CGSize(width: 18, height: 18))
        gc.stroke(p, with: .color(color.opacity(0.55)), lineWidth: 1.2)
        var p2 = Path()
        p2.addRoundedRect(in: CGRect(x: inset + 6, y: inset + 46, width: size.width - 2 * inset - 12, height: size.height - 2 * inset - 92),
                          cornerSize: CGSize(width: 14, height: 14))
        gc.stroke(p2, with: .color(color.opacity(0.3)), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
    }

    static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat { a + (b - a) * CGFloat(t) }
    static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint { CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t)) }
}

extension Comparable {
    func clamped(_ lo: Self, _ hi: Self) -> Self { min(max(self, lo), hi) }
}

/// Short, analytic particle burst for the reveal moment (no per-frame state to leak).
enum Particles {
    static func burst(kind: RevealKind, in gc: GraphicsContext, size: CGSize, t: Double, intensity: Double) {
        guard t < 2.2 else { return }
        let count = Int(70 * intensity)
        let origin = CGPoint(x: size.width / 2, y: size.height * 0.45)
        var rng = SplitMix64(seed: StableHash.fnv1a(kind.rawValue))
        let colors: [Color] = [BodhColor.gold, BodhColor.ivory, BodhColor.saffron, BodhColor.gold.opacity(0.7)]
        for i in 0..<count {
            let a = Double(rng.next() % 6283) / 1000
            let speed = 80 + Double(rng.next() % 220)
            let r = 1.2 + Double(rng.next() % 30) / 10
            let x = origin.x + CGFloat(cos(a) * speed * t)
            let y = origin.y + CGFloat(sin(a) * speed * t + 60 * t * t)
            let alpha = max(0, 1 - t / 2.2)
            gc.fill(RevealArt.circle(CGPoint(x: x, y: y), CGFloat(r)), with: .color(colors[i % colors.count].opacity(alpha)))
        }
    }
}
