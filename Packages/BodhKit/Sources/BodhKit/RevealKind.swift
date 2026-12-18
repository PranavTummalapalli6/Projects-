import Foundation

/// How the person drives a reveal. Every kind also has a "Reveal wisdom" button
/// and a Skip control, so no reveal requires a particular gesture, motion or sound.
public enum RevealInteraction: String, Codable, Sendable {
    case dragUp, dragDown, dragHorizontal, dragOutward, pinchOut, hold, taps, trace, rotate, tilt

    /// Short instruction shown on screen and read by VoiceOver.
    public var defaultPrompt: String {
        switch self {
        case .dragUp: return "Swipe up"
        case .dragDown: return "Swipe down"
        case .dragHorizontal: return "Swipe across"
        case .dragOutward: return "Swipe outward"
        case .pinchOut: return "Pinch outward, or swipe"
        case .hold: return "Press and hold"
        case .taps: return "Tap"
        case .trace: return "Trace the path"
        case .rotate: return "Turn in a circle"
        case .tilt: return "Tilt gently, or drag"
        }
    }

    public var usesDeviceMotion: Bool { self == .tilt }
}

/// The 35 reveal experiences (25-35 added 13 Dec 2026). Raw values are persisted and sent to the server:
/// never rename one, only add new cases.
public enum RevealKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case royalElephant, bananaLeaf, dancingPeacock, wisdomPack, bloomingLotus, flute
    case bengalTiger, pichwaiCow, floatingDiya, rangoli, palmLeafManuscript, monsoon
    case himalayanSunrise, templeDoors, stepwell, banyanTree, riverJourney, jaliWindow
    case silkTextile, pottersWheel, mangoGrove, conchShell, goldenMandala, indianKite
    case trishul, shieldAndSword, gada, bowAndArrow, fishTarget, madhubaniFish
    case turtle, veena, warliVillage, riverCrocodile, spottedDeer
    case fullMoon, risingSun   // 18 Dec 2026: the owner's own paintings and clips

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .royalElephant: return "Royal Elephant"
        case .bananaLeaf: return "Banana Leaf"
        case .dancingPeacock: return "Dancing Peacock"
        case .wisdomPack: return "Royal Wisdom Pack"
        case .bloomingLotus: return "Blooming Lotus"
        case .flute: return "Flute of Wisdom"
        case .bengalTiger: return "Bengal Tiger"
        case .pichwaiCow: return "Pichwai Cow"
        case .floatingDiya: return "Floating Diya"
        case .rangoli: return "Rangoli"
        case .palmLeafManuscript: return "Palm-Leaf Manuscript"
        case .monsoon: return "Monsoon"
        case .himalayanSunrise: return "Himalayan Sunrise"
        case .templeDoors: return "Ornamental Doors"
        case .stepwell: return "Stepwell"
        case .banyanTree: return "Banyan Tree"
        case .riverJourney: return "River Journey"
        case .jaliWindow: return "Jali Window"
        case .silkTextile: return "Silk Textile"
        case .pottersWheel: return "Potter's Wheel"
        case .mangoGrove: return "Mango Grove"
        case .conchShell: return "Conch Shell"
        case .goldenMandala: return "Golden Mandala"
        case .indianKite: return "Kite Festival"
        case .trishul: return "Trishul"
        case .shieldAndSword: return "Shield and Sword"
        case .gada: return "Gada"
        case .bowAndArrow: return "Bow and Arrow"
        case .fishTarget: return "Fish Target"
        case .madhubaniFish: return "Madhubani Fish"
        case .turtle: return "Turtle"
        case .veena: return "Veena"
        case .warliVillage: return "Warli Village"
        case .riverCrocodile: return "River Crocodile"
        case .spottedDeer: return "Spotted Deer"
        case .fullMoon: return "Full Moon"
        case .risingSun: return "Rising Sun"
        }
    }

    /// The visual language the procedural artwork draws on (see ART_ASSET_MANIFEST.md).
    public var tradition: String {
        switch self {
        case .royalElephant: return "Rajput miniature"
        case .bananaLeaf: return "Indian botanical"
        case .dancingPeacock: return "Pichwai"
        case .wisdomPack: return "Royal textile ornament"
        case .bloomingLotus: return "Pichwai"
        case .flute: return "Pahari painting"
        case .bengalTiger: return "Gond"
        case .pichwaiCow: return "Pichwai"
        case .floatingDiya: return "Festival lamp"
        case .rangoli: return "Rangoli and kolam"
        case .palmLeafManuscript: return "Palm-leaf manuscript"
        case .monsoon: return "Rajput miniature"
        case .himalayanSunrise: return "Pahari landscape"
        case .templeDoors: return "Carved architecture"
        case .stepwell: return "Stepwell architecture"
        case .banyanTree: return "Madhubani"
        case .riverJourney: return "Kalamkari"
        case .jaliWindow: return "Mughal jali"
        case .silkTextile: return "Banarasi brocade"
        case .pottersWheel: return "Village pottery"
        case .mangoGrove: return "Indian botanical"
        case .conchShell: return "Coastal ornament"
        case .goldenMandala: return "Geometric ornament"
        case .indianKite: return "Uttarayan kite festival"
        case .trishul, .fishTarget: return "Pattachitra"
        case .shieldAndSword, .gada, .veena: return "Thanjavur gold-leaf"
        case .bowAndArrow, .spottedDeer: return "Kalamkari"
        case .madhubaniFish: return "Madhubani"
        case .turtle, .riverCrocodile: return "Gond"
        case .warliVillage: return "Warli"
        case .fullMoon: return "Sanjhi paper-cut"
        case .risingSun: return "Indian miniature"
        }
    }

    /// The gesture, fitted to what the reveal's clip does (owner, 18 Dec 2026): the sun and the
    /// trishul rise, the sword is drawn upward, the gada strikes down, the turtle slides down into
    /// the pond, the crocodile glides across, the moon fills with light while held.
    public var interaction: RevealInteraction {
        switch self {
        case .royalElephant, .himalayanSunrise, .indianKite, .trishul, .madhubaniFish,
             .shieldAndSword, .risingSun: return .dragUp
        case .stepwell, .palmLeafManuscript, .silkTextile, .bowAndArrow, .gada, .turtle: return .dragDown
        case .wisdomPack, .bengalTiger, .jaliWindow, .mangoGrove, .riverCrocodile: return .dragHorizontal
        case .templeDoors: return .dragOutward
        case .bananaLeaf, .dancingPeacock: return .pinchOut   // the tail fans out like spreading fingers
        case .bloomingLotus, .floatingDiya, .fullMoon: return .hold
        case .pichwaiCow, .fishTarget, .spottedDeer, .banyanTree: return .taps   // a tap startles the birds into flight
        case .rangoli, .flute, .veena, .warliVillage: return .trace
        case .pottersWheel, .goldenMandala, .conchShell: return .rotate
        case .monsoon, .riverJourney: return .tilt
        }
    }

    public var prompt: String {
        switch self {
        case .royalElephant: return "Swipe up along the trunk"
        case .bananaLeaf: return "Pinch outward to unfold the leaf"
        case .dancingPeacock: return "Spread two fingers to fan the tail"
        case .wisdomPack: return "Swipe across to open the seal"
        case .bloomingLotus: return "Press and hold the bud"
        case .flute: return "Trace along the flute"
        case .bengalTiger: return "Swipe the leaves aside"
        case .pichwaiCow: return "Tap to bring the flowers"
        case .floatingDiya: return "Press and hold to light the lamp"
        case .rangoli: return "Trace the circle"
        case .palmLeafManuscript: return "Swipe down to open the leaves"
        case .monsoon: return "Tilt gently, or drag the rain"
        case .himalayanSunrise: return "Swipe up to raise the sun"
        case .templeDoors: return "Swipe outward to open the doors"
        case .stepwell: return "Swipe down into the well"
        case .banyanTree: return "Tap the tree to set the birds flying"
        case .riverJourney: return "Tilt, or drag along the river"
        case .jaliWindow: return "Slide the lattice"
        case .silkTextile: return "Swipe down to unfold the silk"
        case .pottersWheel: return "Turn the wheel in a circle"
        case .mangoGrove: return "Swipe through the leaves"
        case .conchShell: return "Circle the shell to wake its spiral"
        case .goldenMandala: return "Turn the outer ring to open the lotus"
        case .indianKite: return "Swipe up to fly the kite"
        case .trishul: return "Swipe up to raise the trishul"
        case .shieldAndSword: return "Swipe up to draw the sword"
        case .gada: return "Swipe down to strike with the gada"
        case .bowAndArrow: return "Swipe down to draw the bow"
        case .fishTarget: return "Tap to loose the arrow"
        case .madhubaniFish: return "Swipe up to make the fish leap"
        case .turtle: return "Swipe down to guide the turtle into the pond"
        case .veena: return "Trace across the strings"
        case .warliVillage: return "Trace the path to the well"
        case .riverCrocodile: return "Swipe across to send the crocodile gliding"
        case .spottedDeer: return "Tap to wake the deer"
        case .fullMoon: return "Press and hold to fill the moonlight"
        case .risingSun: return "Swipe up to lift the sun from the clouds"
        }
    }

    /// Number of taps for `.taps` kinds. One: the prompt says "Tap", so the first tap starts the
    /// reveal (owner, 14 Dec 2026; with 4 it only started on the third tap).
    public var tapCount: Int { 1 }

    /// SF Symbol used inside the small emblem medallion (Friends list, Collection).
    public var emblemSymbol: String {
        switch self {
        case .royalElephant: return "drop.fill"
        case .bananaLeaf: return "leaf.fill"
        case .dancingPeacock: return "fan.fill"
        case .wisdomPack: return "gift.fill"
        case .bloomingLotus: return "camera.macro"
        case .flute: return "music.note"
        case .bengalTiger: return "pawprint.fill"
        case .pichwaiCow: return "sparkles"
        case .floatingDiya: return "flame.fill"
        case .rangoli: return "circle.hexagongrid.fill"
        case .palmLeafManuscript: return "scroll.fill"
        case .monsoon: return "cloud.rain.fill"
        case .himalayanSunrise: return "sun.horizon.fill"
        case .templeDoors: return "door.left.hand.open"
        case .stepwell: return "square.stack.3d.down.forward.fill"
        case .banyanTree: return "tree.fill"
        case .riverJourney: return "water.waves"
        case .jaliWindow: return "square.grid.3x3.fill"
        case .silkTextile: return "rectangle.portrait.on.rectangle.portrait.angled.fill"
        case .pottersWheel: return "circle.circle.fill"
        case .mangoGrove: return "leaf.circle.fill"
        case .conchShell: return "hurricane"
        case .goldenMandala: return "seal.fill"
        case .indianKite: return "diamond.fill"
        case .trishul: return "bolt.fill"
        case .shieldAndSword: return "shield.fill"
        case .gada: return "hammer.fill"
        case .bowAndArrow: return "arrow.up.right"
        case .fishTarget: return "scope"
        case .madhubaniFish: return "fish.fill"
        case .turtle: return "tortoise.fill"
        case .veena: return "guitars.fill"
        case .warliVillage: return "figure.walk"
        case .riverCrocodile: return "lizard.fill"
        case .spottedDeer: return "hare.fill"
        case .fullMoon: return "moon.stars.fill"
        case .risingSun: return "sun.max.fill"
        }
    }

    /// Index into the brand palette used for the emblem's medallion.
    public var paletteIndex: Int { RevealKind.allCases.firstIndex(of: self)! % 6 }
}
