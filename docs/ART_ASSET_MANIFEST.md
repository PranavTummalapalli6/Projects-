# Art asset manifest

**No third-party artwork, photographs, fonts or sounds are used.** Every visual in the app is
drawn in code with SwiftUI `Canvas` and SF Symbols, and the only sound is a bell synthesised at
run time. The app icon is rendered by `Scripts/render_icon.swift`.

The 24 reveals take their *visual language* — flat colour, borders, motifs, palette — from Indian
craft and painting traditions. They are original drawings, not copies of any particular work.

| # | Reveal | Tradition it draws on | Gesture | Source file |
|---|---|---|---|---|
| 1 | Royal Elephant | Kerala mural | Swipe up | Experiences1.swift |
| 2 | Banana Leaf | South Indian botanical | Pinch out (or swipe) | Experiences1.swift |
| 3 | Dancing Peacock | Mughal miniature | Swipe up | Experiences1.swift |
| 4 | Royal Wisdom Pack | Block-print textile | Swipe across | Experiences1.swift |
| 5 | Blooming Lotus | Pichwai | Press and hold | Experiences1.swift |
| 6 | Flute of Wisdom | Pahari painting | Swipe across | Experiences1.swift |
| 7 | Bengal Tiger | Gond | Swipe across | Experiences2.swift |
| 8 | Pichwai Cow | Pichwai | Tap 4 times | Experiences2.swift |
| 9 | Floating Diya | Festival lamp | Press and hold | Experiences2.swift |
| 10 | Rangoli | Rangoli and kolam | Trace a circle | Experiences2.swift |
| 11 | Palm-Leaf Manuscript | Palm-leaf manuscript | Swipe down | Experiences2.swift |
| 12 | Monsoon | Rajput miniature | Tilt (or drag) | Experiences2.swift |
| 13 | Himalayan Sunrise | Pahari landscape | Swipe up | Experiences3.swift |
| 14 | Ornamental Doors | Carved architecture | Swipe outward | Experiences3.swift |
| 15 | Stepwell | Stepwell architecture | Swipe down | Experiences3.swift |
| 16 | Banyan Tree | Madhubani | Trace | Experiences3.swift |
| 17 | River Journey | Kalamkari | Tilt (or drag) | Experiences3.swift |
| 18 | Jali Window | Mughal jali | Swipe across | Experiences3.swift |
| 19 | Silk Textile | Banarasi brocade | Swipe down | Experiences4.swift |
| 20 | Potter's Wheel | Village pottery | Turn in a circle | Experiences4.swift |
| 21 | Mango Grove | Indian botanical | Tap 4 times | Experiences4.swift |
| 22 | Conch Shell | Coastal ornament | Turn in a circle | Experiences4.swift |
| 23 | Golden Mandala | Geometric ornament | Turn in a circle | Experiences4.swift |
| 24 | Kite Festival | Uttarayan kite festival | Swipe up | Experiences4.swift |

Every reveal can also be completed with the **Reveal wisdom** button or skipped.

## Emblems

The small round emblem shown next to a quote (Today card, Collection, Friends) is a brand-colour
medallion with an SF Symbol chosen per reveal (`RevealKind.emblemSymbol`). SF Symbols are licensed
by Apple for use in apps on Apple platforms.

## Placeholder status

The reveals are complete and tested (they render, respond to their gestures and progress visibly —
see `RevealArtRenderTests`), but they are drawn procedurally and are simpler than commissioned
illustration. If you commission an illustrator later, keep this table as the brief, get a written
licence for each piece, and record it here.

## Brand

Colours from the brand sheet: Forest `#233C33`, Gold `#D9C38D`, Ivory, Maroon and Indigo (exact
values in `Packages/BodhKit/Sources/BodhKit/Theme.swift`). Icon: gold line-art lotus on forest green.
