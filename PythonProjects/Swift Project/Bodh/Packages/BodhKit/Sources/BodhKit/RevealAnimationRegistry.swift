import Foundation

/// Where one reveal's premium (artwork + Rive) version stands. Ordered: a later stage implies
/// the earlier ones. Only `productionReady` reveals are played with Rive in a Release build;
/// everything else keeps the procedural SwiftUI Canvas scene, which stays the fallback
/// until a replacement is implemented, tested and visually approved by the owner.
public enum AnimationProductionStatus: Int, Codable, Sendable, Comparable, CaseIterable {
    /// Spec and prompts written; no artwork yet.
    case scaffolding = 0
    /// Prompts handed over; waiting for the owner to generate artwork in ChatGPT.
    case awaitingArt
    /// Artwork generated; waiting for the owner's approval of the art.
    case awaitingApproval
    /// Rive scene built from approved art (RML source compiles, contract wired).
    case implemented
    /// Quality-gate previews rendered and app tests run against the built .riv.
    case locallyTested
    /// A .riv was produced by `rive --publish` (owner-approved; counts toward the free allowance).
    case published
    /// The owner looked at it on a device and approved it.
    case visuallyApproved
    /// Bundled, approved and allowed to replace the Canvas scene in Release.
    case productionReady

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public var label: String {
        switch self {
        case .scaffolding: return "Scaffolding"
        case .awaitingArt: return "Awaiting art"
        case .awaitingApproval: return "Awaiting art approval"
        case .implemented: return "Implemented"
        case .locallyTested: return "Locally tested"
        case .published: return "Published (.riv)"
        case .visuallyApproved: return "Visually approved"
        case .productionReady: return "Production-ready"
        }
    }
}

/// The data-binding contract every Bodh reveal .riv exposes (view model `RevealVM`).
/// The Rive file never contains the quotation: the quote is native SwiftUI text.
public enum RevealContract {
    public static let viewModel = "RevealVM"
    public static let stateMachine = "Reveal"
    /// Number 0...100 (Rive blend weights run 0-100). Driven by the gesture.
    public static let interactionProgress = "interactionProgress"
    /// Boolean, set true once when the reveal threshold is crossed (or Reveal/Skip is pressed).
    public static let revealRequested = "revealRequested"
    /// Boolean. True jumps straight to the final frame.
    public static let reducedMotion = "reducedMotion"
    /// Numbers -1...1 for optional parallax. Always 0 when motion is off.
    public static let tiltX = "tiltX"
    public static let tiltY = "tiltY"
    /// Optional outputs a file may write. The app never depends on them: completion is owned by
    /// `RevealStateMachine` and saved before any animation plays.
    public static let quoteShouldAppear = "quoteShouldAppear"
    public static let revealCompleted = "revealCompleted"

    public static let inputs = [interactionProgress, revealRequested, reducedMotion, tiltX, tiltY]
    public static let outputs = [quoteShouldAppear, revealCompleted]

    /// Maps 0...1 gesture progress onto the 0...100 blend axis, clamped.
    public static func blendValue(forProgress p: Double) -> Float {
        guard p.isFinite else { return 0 }
        return Float(min(1, max(0, p)) * 100)
    }
}

public struct RevealAnimationEntry: Sendable, Equatable {
    public let kind: RevealKind
    /// Bundle resource name of the .riv, without extension (snake_case of the kind).
    public let riveResource: String
    public let artboard: String
    public let status: AnimationProductionStatus
    /// 1 = first to be built. Matches the brief's flagship order.
    public let buildOrder: Int
}

public enum RevealAnimationRegistry {
    /// Flagship order from the brief; the rest follow in `RevealKind.allCases` order.
    public static let flagshipOrder: [RevealKind] = [
        .royalElephant, .dancingPeacock, .wisdomPack, .bananaLeaf, .bloomingLotus, .bengalTiger,
    ]

    /// Current status of each premium reveal. Update only with evidence (see docs/ANIMATION_PROGRESS.md).
    static let statuses: [RevealKind: AnimationProductionStatus] = [
        // Prompts written and the Rive scaffold (placeholder geometry + contract) verified with the CLI.
        .royalElephant: .productionReady,
    ]

    public static func entry(for kind: RevealKind) -> RevealAnimationEntry {
        RevealAnimationEntry(kind: kind,
                             riveResource: resourceName(for: kind),
                             artboard: artboardName(for: kind),
                             status: statuses[kind] ?? .scaffolding,
                             buildOrder: buildOrder(of: kind))
    }

    public static var all: [RevealAnimationEntry] {
        RevealKind.allCases.map(entry(for:)).sorted { $0.buildOrder < $1.buildOrder }
    }

    public static func buildOrder(of kind: RevealKind) -> Int {
        if let i = flagshipOrder.firstIndex(of: kind) { return i + 1 }
        let rest = RevealKind.allCases.filter { !flagshipOrder.contains($0) }
        return flagshipOrder.count + (rest.firstIndex(of: kind) ?? 0) + 1
    }

    /// `royalElephant` → `royal_elephant`.
    public static func resourceName(for kind: RevealKind) -> String {
        var out = ""
        for ch in kind.rawValue {
            if ch.isUppercase { out += "_" + ch.lowercased() } else { out.append(ch) }
        }
        return out
    }

    /// `royalElephant` → `RoyalElephant`.
    public static func artboardName(for kind: RevealKind) -> String {
        kind.rawValue.prefix(1).uppercased() + kind.rawValue.dropFirst()
    }

    /// Whether to play the Rive version. Requires the .riv to be bundled, and either a
    /// production-ready status or (in development only) an explicit preview override.
    public static func shouldUseRive(for kind: RevealKind, resourceExists: Bool,
                                     allowUnapprovedPreview: Bool = false) -> Bool {
        guard resourceExists else { return false }
        let status = entry(for: kind).status
        if status >= .productionReady { return true }
        return allowUnapprovedPreview && status >= .implemented
    }
}

// MARK: - Video reveals (route chosen 12 Dec 2026)

/// One reveal clip: a ChatGPT still animated in Google Vids (Veo), with the clip's own sound.
/// The gesture scrubs `0...scrubEnd`; crossing the reveal plays on; the quote card appears at
/// `settleAt`, when the clip has calmed; the last frame is held underneath.
/// With a `soundtrack`, the clip's own sound is replaced by that bundled audio, started at
/// clip time `soundtrackStart` and ending with the clip.
public struct RevealVideoSpec: Equatable, Sendable {
    public let resource: String           // bundled <resource>.mp4
    public let pixelSize: CGSizeValue     // the clip's frame size
    public let scrubEnd: Double           // seconds driven by the gesture
    public let settleAt: Double           // seconds: when the quote may appear
    /// Where to crop when the screen is narrower than the clip: 0 keeps the left edge,
    /// 0.5 crops evenly, 1 keeps the right edge.
    public let cropAlignX: Double
    /// The empty space in the clip's last frame, as fractions of the clip (0...1), where the
    /// quote box goes.
    public let quoteArea: UnitRect
    /// Bundled <soundtrack>.m4a played in place of the clip's own sound, or nil.
    public let soundtrack: String?
    /// Clip time (seconds) at which the soundtrack starts.
    public let soundtrackStart: Double

    public init(resource: String, pixelSize: CGSizeValue, scrubEnd: Double, settleAt: Double, cropAlignX: Double,
                quoteArea: UnitRect = UnitRect(x0: 0.1, y0: 0.2, x1: 0.9, y1: 0.7),
                soundtrack: String? = nil, soundtrackStart: Double = 0) {
        self.resource = resource; self.pixelSize = pixelSize; self.scrubEnd = scrubEnd
        self.settleAt = settleAt; self.cropAlignX = cropAlignX; self.quoteArea = quoteArea
        self.soundtrack = soundtrack; self.soundtrackStart = soundtrackStart
    }

    /// A 6 s Google Vids clip at 1080 x 1920, cropped evenly on narrow screens.
    static func vids(_ resource: String, scrub: Double, settle: Double, quote: UnitRect,
                     soundtrack: String? = nil, soundtrackStart: Double = 0) -> RevealVideoSpec {
        RevealVideoSpec(resource: resource, pixelSize: CGSizeValue(width: 1080, height: 1920),
                        scrubEnd: scrub, settleAt: settle, cropAlignX: 0.5, quoteArea: quote,
                        soundtrack: soundtrack, soundtrackStart: soundtrackStart)
    }

    /// Seconds after `now` (clip time) until the soundtrack should start; nil without one.
    public func secondsUntilSoundtrack(from now: Double) -> Double? {
        guard soundtrack != nil else { return nil }
        guard now.isFinite else { return soundtrackStart }
        return max(0, soundtrackStart - now)
    }

    /// Where the clip's frame lands in a container it fills (aspect fill, cropped by `cropAlignX`).
    public func frame(inWidth w: Double, height h: Double) -> RectValue {
        guard w > 0, h > 0, pixelSize.width > 0, pixelSize.height > 0 else { return RectValue(x: 0, y: 0, width: w, height: h) }
        let scale = max(w / pixelSize.width, h / pixelSize.height)
        let fw = pixelSize.width * scale, fh = pixelSize.height * scale
        return RectValue(x: (w - fw) * min(1, max(0, cropAlignX)), y: (h - fh) / 2, width: fw, height: fh)
    }

    /// The quote area in container points, trimmed to what is on screen.
    public func quoteRect(inWidth w: Double, height h: Double) -> RectValue {
        let f = frame(inWidth: w, height: h)
        let x0 = max(0, f.x + quoteArea.x0 * f.width), x1 = min(w, f.x + quoteArea.x1 * f.width)
        let y0 = max(0, f.y + quoteArea.y0 * f.height), y1 = min(h, f.y + quoteArea.y1 * f.height)
        return RectValue(x: x0, y: y0, width: max(0, x1 - x0), height: max(0, y1 - y0))
    }

    /// Clip time for a gesture progress (0...1). Never NaN, never past `scrubEnd`.
    public func scrubTime(forProgress p: Double) -> Double {
        guard p.isFinite else { return 0 }
        return min(1, max(0, p)) * scrubEnd
    }

    /// How long after the reveal starts (from clip time `now`) the quote should wait.
    public func secondsUntilSettle(from now: Double) -> Double {
        guard now.isFinite else { return 0 }
        return max(0, settleAt - now)
    }
}

/// A rectangle in fractions (0...1) of an image.
public struct UnitRect: Equatable, Sendable {
    public let x0: Double, y0: Double, x1: Double, y1: Double
    public init(x0: Double, y0: Double, x1: Double, y1: Double) { self.x0 = x0; self.y0 = y0; self.x1 = x1; self.y1 = y1 }
}

/// A plain rectangle in points.
public struct RectValue: Equatable, Sendable {
    public let x: Double, y: Double, width: Double, height: Double
    public init(x: Double, y: Double, width: Double, height: Double) { self.x = x; self.y = y; self.width = width; self.height = height }
    public var midX: Double { x + width / 2 }
    public var midY: Double { y + height / 2 }
}

/// A plain width/height pair, so the spec stays Sendable and Foundation-only.
public struct CGSizeValue: Equatable, Sendable {
    public let width: Double, height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

public enum RevealVideoRegistry {
    private static func r(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> UnitRect {
        UnitRect(x0: x0, y0: y0, x1: x1, y1: y1)
    }

    /// Timings read from each clip's frames (14 Dec 2026). `scrub` is the build-up the gesture
    /// drives; `settle` is when the motion has calmed and the quote appears. The quote area is
    /// the empty space in the last frame; the box is centred on it.
    public static let specs: [RevealKind: RevealVideoSpec] = [
        // 8 s Vids clip: trunk rises 0-1.5 s, water 2.5-5 s, still from 5.5 s.
        // Cropped mostly from the left so the raised trunk stays on screen.
        .royalElephant: RevealVideoSpec(resource: "royal_elephant", pixelSize: CGSizeValue(width: 1080, height: 1920),
                                        scrubEnd: 1.8, settleAt: 5.4, cropAlignX: 0.85,
                                        // The night sky above the elephant, left of the raised trunk.
                                        quoteArea: UnitRect(x0: 0.14, y0: 0.10, x1: 0.94, y1: 0.48)),
        // The parcel unties and the leaves open flat (1.5-3.0 s); quote on the broad centre leaf.
        .bananaLeaf: .vids("banana_leaf", scrub: 1.6, settle: 3.6, quote: r(0.15, 0.15, 0.85, 0.55)),
        // The peacock turns and fans (2.5-4.0 s); quote in the dark green above the fan.
        .dancingPeacock: .vids("dancing_peacock", scrub: 2.4, settle: 4.0, quote: r(0.12, 0.07, 0.88, 0.38)),
        // The flap opens and a blank card rises out of the pack (1-4 s); the quote sits on the card.
        .wisdomPack: .vids("wisdom_pack", scrub: 2.0, settle: 4.0, quote: r(0.22, 0.16, 0.70, 0.50)),
        // The bud blooms (1.5-3.0 s); quote in the dark water above the flower.
        .bloomingLotus: .vids("blooming_lotus", scrub: 1.8, settle: 3.5, quote: r(0.12, 0.08, 0.88, 0.46)),
        // Golden air runs along the flute from 0.5 s, rises as ribbons and fades by 5.5 s.
        // Original bansuri music (flute_raga.m4a) replaces the clip's sound from 0.5 s to the end.
        .flute: .vids("flute", scrub: 0.4, settle: 5.0, quote: r(0.10, 0.08, 0.90, 0.52),
                      soundtrack: "flute_raga", soundtrackStart: 0.5),
        // The tiger rises out of the leaves and roars (2-4.5 s); quote in the pale sky between the trees.
        .bengalTiger: .vids("bengal_tiger", scrub: 1.8, settle: 4.8, quote: r(0.15, 0.04, 0.85, 0.34)),
        // Petals drift over the green above the cow (2.5-5 s).
        .pichwaiCow: .vids("pichwai_cow", scrub: 1.5, settle: 4.2, quote: r(0.15, 0.10, 0.85, 0.46)),
        // The diya lights (1.5 s) and ripples spread; quote in the dark night above it.
        .floatingDiya: .vids("floating_diya", scrub: 1.4, settle: 4.0, quote: r(0.08, 0.22, 0.92, 0.58)),
        // Coloured powder fills the outline (1.5-3.5 s); quote in the middle of the rangoli.
        .rangoli: .vids("rangoli", scrub: 1.4, settle: 3.8, quote: r(0.20, 0.33, 0.80, 0.68)),
        // The cord unties and the leaves fan open (1.5-3.5 s); quote on the green cloth below.
        .palmLeafManuscript: .vids("palm_leaf_manuscript", scrub: 2.0, settle: 4.0, quote: r(0.10, 0.48, 0.90, 0.86)),
        // Lightning, cranes and the peacock dancing (0.5-3.5 s); quote in the rain sky.
        .monsoon: .vids("monsoon", scrub: 1.6, settle: 4.0, quote: r(0.10, 0.12, 0.90, 0.55)),
        // The sun clears the peaks and a golden wind passes (1.5-3.5 s); quote in the sky.
        .himalayanSunrise: .vids("himalayan_sunrise", scrub: 2.4, settle: 4.0, quote: r(0.10, 0.08, 0.90, 0.52)),
        // The doors part and swing open (2-4.5 s); quote in the bright doorway.
        .templeDoors: .vids("temple_doors", scrub: 2.0, settle: 4.2, quote: r(0.24, 0.15, 0.76, 0.80)),
        // The view descends the steps to the pool (0-4.5 s); quote over the green water.
        .stepwell: .vids("stepwell", scrub: 2.0, settle: 4.6, quote: r(0.10, 0.38, 0.90, 0.85)),
        // The birds lift off and settle again (2.5-4 s); quote inside the ring of branches.
        .banyanTree: .vids("banyan_tree", scrub: 2.2, settle: 4.0, quote: r(0.20, 0.12, 0.80, 0.58)),
        // The boat sails the river all the way; quote on the open cloth inside the bend.
        .riverJourney: .vids("river_journey", scrub: 2.0, settle: 4.0, quote: r(0.05, 0.26, 0.75, 0.62)),
        // The screen glows and swings open on the garden (1-4.5 s); quote in the opening.
        .jaliWindow: .vids("jali_window", scrub: 2.4, settle: 4.4, quote: r(0.22, 0.22, 0.82, 0.75)),
        // The folded sari unfurls (1.5-3.5 s); quote on the plain red silk.
        .silkTextile: .vids("silk_textile", scrub: 1.4, settle: 3.8, quote: r(0.08, 0.33, 0.92, 0.68)),
        // A golden swirl paints the pot (1.5-4 s); quote on the plain wall above.
        .pottersWheel: .vids("potters_wheel", scrub: 1.4, settle: 4.2, quote: r(0.10, 0.10, 0.90, 0.48)),
        // The leaves part to a sunlit clearing (2.5-4.5 s); quote in the clearing.
        .mangoGrove: .vids("mango_grove", scrub: 2.2, settle: 4.8, quote: r(0.20, 0.20, 0.80, 0.66)),
        // 18 Dec 2026: clips for 22-35 plus the new moon and sun, timings read from their frames.
        // A golden spiral winds round the shell (0.5-2 s), then rings spread on the water; quote above it.
        .conchShell: .vids("conch_shell", scrub: 1.6, settle: 4.4, quote: r(0.10, 0.10, 0.90, 0.52)),
        // The centre opens into a gold lotus (1-2.5 s) and light runs round the ring; quote over the mandala.
        .goldenMandala: .vids("golden_mandala", scrub: 2.0, settle: 4.4, quote: r(0.18, 0.34, 0.82, 0.66)),
        // The kite climbs from the roof to the top right (0.5-3 s); quote in the sky left of it.
        .indianKite: .vids("indian_kite", scrub: 2.0, settle: 3.6, quote: r(0.05, 0.12, 0.60, 0.60)),
        // The trishul rises out of the water (1-2.5 s), a gold halo, then it glows; quote above it.
        .trishul: .vids("trishul", scrub: 2.0, settle: 4.6, quote: r(0.18, 0.15, 0.82, 0.44)),
        // The sword is drawn up out of its scabbard (1-2 s) and swirls back; quote in the green field.
        .shieldAndSword: .vids("shield_and_sword", scrub: 1.6, settle: 4.8, quote: r(0.12, 0.18, 0.88, 0.52)),
        // The gada lifts (1-2 s) and smashes a stone (2.5-3.5 s); quote in the dark field.
        .gada: .vids("gada", scrub: 2.0, settle: 4.4, quote: r(0.12, 0.18, 0.88, 0.52)),
        // The bow rises and shoots a flower burst (1-4 s), petals fall to 5 s; quote on the parchment.
        .bowAndArrow: .vids("bow_and_arrow", scrub: 1.8, settle: 5.0, quote: r(0.15, 0.14, 0.85, 0.50)),
        // The fish turns (0-2.2 s), Arjuna's arrow strikes it at 2.5 s; quote right of Arjuna, below the fish.
        .fishTarget: .vids("fish_target", scrub: 2.2, settle: 4.4, quote: r(0.40, 0.34, 0.95, 0.56)),
        // The fish leaps out of the waves and dives back (1.5-4 s); quote inside the arch.
        .madhubaniFish: .vids("madhubani_fish", scrub: 2.0, settle: 4.4, quote: r(0.12, 0.12, 0.88, 0.56)),
        // The turtle steps off the rock into the pond (1-3 s); quote on the parchment above.
        .turtle: .vids("turtle", scrub: 2.4, settle: 3.8, quote: r(0.18, 0.26, 0.82, 0.62)),
        // Gold sound rings spread from the strings (1-5 s); quote in the maroon arch.
        .veena: .vids("veena", scrub: 1.6, settle: 5.0, quote: r(0.10, 0.16, 0.90, 0.48)),
        // The women dance by the well and a gold tree blooms (1-4.5 s); quote in the open field.
        .warliVillage: .vids("warli_village", scrub: 2.0, settle: 4.6, quote: r(0.10, 0.22, 0.90, 0.56)),
        // The crocodile surges and turns in swirls (1-4 s); quote over the open water.
        .riverCrocodile: .vids("river_crocodile", scrub: 1.8, settle: 4.4, quote: r(0.08, 0.27, 0.80, 0.52)),
        // The deer lifts its head and leaps, petals fall (1-4.5 s). Vids made it landscape with white
        // bars; it is cropped back to portrait (Scripts/ProcessVideo/crop_to_portrait.swift).
        .spottedDeer: .vids("spotted_deer", scrub: 1.4, settle: 4.8, quote: r(0.22, 0.10, 0.78, 0.42)),
        // Moonbeams fall (1-2.5 s), a paper-lace halo opens and fades (3-4.2 s); quote in the night sky.
        .fullMoon: .vids("full_moon", scrub: 2.4, settle: 4.6, quote: r(0.10, 0.32, 0.90, 0.66)),
        // The sun rises out of the clouds (0.5-3 s) and flares; quote in the dusk sky above it.
        .risingSun: .vids("rising_sun", scrub: 2.6, settle: 4.4, quote: r(0.10, 0.14, 0.90, 0.52)),
    ]

    public static func spec(for kind: RevealKind) -> RevealVideoSpec? { specs[kind] }
}

// MARK: - Still paintings (13 Dec 2026)

/// A reveal shown with the owner's 9:16 still painting (asset `Backdrop_<kind>`) until its clip
/// exists. The gesture unveils the painting; the quote goes in its empty space.
public struct RevealStillSpec: Equatable, Sendable {
    public let pixelSize: CGSizeValue
    public let quoteArea: UnitRect

    public init(pixelSize: CGSizeValue = CGSizeValue(width: 1080, height: 1920), quoteArea: UnitRect) {
        self.pixelSize = pixelSize; self.quoteArea = quoteArea
    }

    /// The painting as a centred, cropped clip with the same layout rules as a video.
    var asLayout: RevealVideoSpec {
        RevealVideoSpec(resource: "", pixelSize: pixelSize, scrubEnd: 0, settleAt: 0, cropAlignX: 0.5, quoteArea: quoteArea)
    }

    public func frame(inWidth w: Double, height h: Double) -> RectValue { asLayout.frame(inWidth: w, height: h) }
    public func quoteRect(inWidth w: Double, height h: Double) -> RectValue { asLayout.quoteRect(inWidth: w, height: h) }
}

public enum RevealStillRegistry {
    /// Empty space measured on each painting, as fractions of the 9:16 frame
    /// (kept in step with AREA in Scripts/ProcessArtwork/generate_video_prompts.py).
    /// 18 Dec 2026: these reveals now have clips (which always come first); the still is only the
    /// fallback if a clip cannot load. The painting is the clip's last frame (its backdrop), and the
    /// quote area matches the clip's.
    public static let specs: [RevealKind: RevealStillSpec] = [
        .trishul: RevealStillSpec(quoteArea: UnitRect(x0: 0.18, y0: 0.15, x1: 0.82, y1: 0.44)),
        .shieldAndSword: RevealStillSpec(quoteArea: UnitRect(x0: 0.12, y0: 0.18, x1: 0.88, y1: 0.52)),
        .gada: RevealStillSpec(quoteArea: UnitRect(x0: 0.12, y0: 0.18, x1: 0.88, y1: 0.52)),
        .bowAndArrow: RevealStillSpec(quoteArea: UnitRect(x0: 0.15, y0: 0.14, x1: 0.85, y1: 0.50)),
        .fishTarget: RevealStillSpec(quoteArea: UnitRect(x0: 0.40, y0: 0.34, x1: 0.95, y1: 0.56)),
        .madhubaniFish: RevealStillSpec(quoteArea: UnitRect(x0: 0.12, y0: 0.12, x1: 0.88, y1: 0.56)),
        .turtle: RevealStillSpec(quoteArea: UnitRect(x0: 0.18, y0: 0.26, x1: 0.82, y1: 0.62)),
        .veena: RevealStillSpec(quoteArea: UnitRect(x0: 0.10, y0: 0.16, x1: 0.90, y1: 0.48)),
        .warliVillage: RevealStillSpec(quoteArea: UnitRect(x0: 0.10, y0: 0.22, x1: 0.90, y1: 0.56)),
        .riverCrocodile: RevealStillSpec(quoteArea: UnitRect(x0: 0.08, y0: 0.27, x1: 0.80, y1: 0.52)),
        .spottedDeer: RevealStillSpec(quoteArea: UnitRect(x0: 0.22, y0: 0.10, x1: 0.78, y1: 0.42)),
        .fullMoon: RevealStillSpec(quoteArea: UnitRect(x0: 0.10, y0: 0.32, x1: 0.90, y1: 0.66)),
        .risingSun: RevealStillSpec(quoteArea: UnitRect(x0: 0.10, y0: 0.14, x1: 0.90, y1: 0.52)),
    ]

    public static func spec(for kind: RevealKind) -> RevealStillSpec? { specs[kind] }
}

/// Where a reveal's painting and quote go, whichever form it has (clip first, then still).
public enum RevealLayout {
    /// The painting's frame in a container it fills, or nil for a drawn reveal.
    public static func frame(for kind: RevealKind, width w: Double, height h: Double) -> RectValue? {
        if let v = RevealVideoRegistry.spec(for: kind) { return v.frame(inWidth: w, height: h) }
        return RevealStillRegistry.spec(for: kind)?.frame(inWidth: w, height: h)
    }

    /// The painting's empty space in container points, or nil for a drawn reveal.
    public static func quoteRect(for kind: RevealKind, width w: Double, height h: Double) -> RectValue? {
        if let v = RevealVideoRegistry.spec(for: kind) { return v.quoteRect(inWidth: w, height: h) }
        return RevealStillRegistry.spec(for: kind)?.quoteRect(inWidth: w, height: h)
    }

    /// True when the reveal ends on a painting (clip or still) rather than drawn art.
    public static func hasPainting(_ kind: RevealKind) -> Bool {
        RevealVideoRegistry.spec(for: kind) != nil || RevealStillRegistry.spec(for: kind) != nil
    }
}
