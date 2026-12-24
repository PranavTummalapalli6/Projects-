import Accelerate
import Foundation

/// Per-cue similarities between two sightings, kept separate so the benchmark can judge each one.
public struct Similarity: Codable, Sendable {
    public var cls, patch, semantics, histogram, colour: Float
    public var score: Float
}

public struct MatchCandidate: Identifiable, Sendable {
    public var id: UUID { garmentID }
    public let garmentID: UUID
    public let score: Float
}

public enum MatchOutcome: Sendable {
    /// Clear match: linked automatically, with undo.
    case confident(MatchCandidate)
    /// Plausible: the person picks from up to three.
    case uncertain([MatchCandidate])
    /// Nothing close enough in the wardrobe.
    case new
}

/// Decides whether two photographs show the same physical garment.
/// Weights and thresholds are set from docs/BENCHMARKS.md, not chosen by feel; scores are
/// similarities, never probabilities.
public struct GarmentMatcher: Sendable {
    public struct Config: Codable, Sendable {
        /// Set on 53 public photos from single events (see docs/BENCHMARKS.md). Provisional until
        /// calibrated on photos of the same clothes taken on different days.
        public var version = "public-2026-12-24-provisional"
        public var cls: Float = 0.35, patch: Float = 0.15, semantics: Float = 0.25, histogram: Float = 0.25
        /// At or above: automatic. Plain trousers and jeans look alike, so bottoms need far more.
        public var acceptUpper: Float = 0.87, acceptLower: Float = 0.93
        /// Lead needed over the runner-up garment before anything is automatic.
        public var margin: Float = 0.03
        /// Below: treated as new.
        public var consider: Float = 0.64
        public init() {}
    }

    public var config: Config
    public init(config: Config = Config()) { self.config = config }

    static func dot(_ a: [Float], _ b: [Float]) -> Float { vDSP.dot(a, b) }

    public func similarity(_ q: GarmentDescriptor, _ r: GarmentDescriptor) -> Similarity? {
        guard q.isComparable(to: r) else { return nil }
        func pair(_ v: [Float]) -> (Float, Float) {
            (vDSP.dot(v[0..<384], r.instance[0..<384]), vDSP.dot(v[384..<768], r.instance[384..<768]))
        }
        let s = pair(q.instance), m = pair(q.instanceMirrored)
        let (cls, patch) = s.0 + s.1 >= m.0 + m.1 ? s : m
        let sem = Self.dot(q.semantics, r.semantics)
        // Bhattacharyya overlap of lightness (first 8) and chroma (rest); chroma survives lighting better.
        func overlap(_ x: Range<Int>) -> Float { x.reduce(Float(0)) { $0 + (q.histogram[$1] * r.histogram[$1]).squareRoot() } }
        let hist = 0.35 * overlap(0..<8) + 0.65 * overlap(8..<72)
        let colour = max(0, 1 - q.color.distance(to: r.color) / 60)
        let score = config.cls * cls + config.patch * patch + config.semantics * sem + config.histogram * hist
        return Similarity(cls: cls, patch: patch, semantics: sem, histogram: hist, colour: colour, score: score)
    }

    /// Best score against any confirmed appearance of each garment.
    public func rank(_ q: GarmentDescriptor, in wardrobe: [(id: UUID, references: [GarmentDescriptor])]) -> [MatchCandidate] {
        wardrobe.compactMap { g in
            g.references.compactMap { similarity(q, $0)?.score }.max().map { MatchCandidate(garmentID: g.id, score: $0) }
        }.sorted { $0.score > $1.score }
    }

    /// `reliable` is false for cut-off or poorly segmented pieces, which are never linked automatically.
    public func outcome(for ranked: [MatchCandidate], slot: GarmentSlot, reliable: Bool = true) -> MatchOutcome {
        let accept = slot.family == "upper" ? config.acceptUpper : config.acceptLower
        guard let best = ranked.first, best.score >= config.consider else { return .new }
        let lead = best.score - (ranked.dropFirst().first?.score ?? 0)
        if reliable, best.score >= accept, lead >= config.margin { return .confident(best) }
        return .uncertain(ranked.prefix(3).filter { $0.score >= config.consider - 0.05 })
    }
}
