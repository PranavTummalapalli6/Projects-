# Bodh artwork style bible

Bodh's reveals are a library of 24 small paintings, each in its own Indian tradition, held together by one palette,
one canvas convention and one rule: the art frames the wisdom, it never carries it. The quote is always native
SwiftUI text.

## Identity

- **Commissioned, not stock.** Every image should look like a professional illustrator painted it for Bodh:
  deliberate composition, a single strong focal point, natural depth, handcrafted detail where it rewards a
  second look, and generous calm space.
- **One tradition per reveal.** Each reveal speaks one visual language faithfully (see the table). Traditions are
  never blended into generic "Indian decorative" imagery.
- **Calm centre.** Each composition reserves a safe text area (default x 202-822, y 390-990 on the
  1024 x 1536 canvas) with a soft, continuous ground so the quote stays readable.

## Brand anchors

| Colour | Hex | Use |
|---|---|---|
| Forest green | `#183E36` | Primary ground, app chrome |
| Antique gold | `#DFC28A` | Accent: lines, glints, frames. Used sparingly |
| Warm ivory | `#F5EAD6` | Text on dark, highlights, paper grounds |
| Deep maroon | `#792E35` | Textiles, caparisons, emphasis |
| Indigo | `#24365E` | Night, water, depth |

Supporting colours: terracotta `#B5603E`, muted saffron `#D99A3E`, peacock blue `#1F5F6B`, sandstone `#D6B98C`,
botanical greens (`#3F7A3A`, `#5C8A3A`, `#4E7D4A`), warm pinks (`#E3A1A8`, `#D98C8C`), earthy reds (`#A33E2B`,
`#9E2F2F`). Each tradition may add its own pigments: Kalamkari's madder and myrobalan, Madhubani's turmeric
and kumkum, and so on. Palettes per reveal are in the specs.

The brand anchors are also the app's `BodhColor` values (`Packages/BodhKit/Sources/BodhKit/Theme.swift`).

## Traditions used

| # | Reveal | Tradition | Must feel like |
|---|---|---|---|
| 01 | Royal Elephant | Rajput miniature | Bundi/Kota elephants: profile, soft grey wash, embroidered jhool |
| 02 | Banana Leaf | Indian botanical (Company school) | Precise natural-history watercolour |
| 03 | Dancing Peacock | Pichwai | Nathdwara garden: crisp outline, flat jewel colour |
| 04 | Royal Wisdom Pack | Royal textile ornament | Brocade and zardozi, an original fictional packet |
| 05 | Blooming Lotus | Pichwai | Kamal Talai lotus pond |
| 06 | Flute of Wisdom | Pahari painting | Kangra moonlit lyricism |
| 07 | Bengal Tiger | Gond | Pattern-filled forms, original drawing |
| 08 | Pichwai Cow | Pichwai | Gentle cows among dense flowers |
| 09 | Floating Diya | Festival lamp | Quiet, dark, warm |
| 10 | Rangoli | Rangoli and kolam | Threshold floor art from above |
| 11 | Palm-Leaf Manuscript | Palm-leaf manuscript | Leaves and covers only; no fabricated script |
| 12 | Monsoon | Rajput miniature (Ragamala) | Indigo clouds, gold lightning, cranes |
| 13 | Himalayan Sunrise | Pahari landscape | Layered ridges, mist |
| 14 | Ornamental Doors | Carved architecture | Teak, brass, floral carving |
| 15 | Stepwell | Stepwell architecture | One-point perspective, sandstone |
| 16 | Banyan Tree | Madhubani | Double outlines, hatching, tree of life |
| 17 | River Journey | Kalamkari | Natural dyes, pen lines |
| 18 | Jali Window | Indo-Islamic jali | Pierced sandstone, light patterns |
| 19 | Silk Textile | Banarasi brocade | Silk with zari |
| 20 | Potter's Wheel | Village pottery | Terracotta and slip |
| 21 | Mango Grove | Indian botanical | Warm afternoon light |
| 22 | Conch Shell | Coastal ornament | Respectful, luminous shell |
| 23 | Golden Mandala | Geometric ornament | Non-religious floral geometry |
| 24 | Kite Festival | Uttarayan | Paper kites over rooftops |

## Canvas convention (all reveals)

- Master concept and every component: **1024 x 1536 PNG**, portrait. Rive artboard: same size.
- **Action-safe column x 162-862.** iPhones show the artboard with cover fit and crop the sides.
- Components are edits of the approved master on the same canvas, so they line up by construction.
  `process_artwork.py` trims them and records their offset; Rive places them there.
- Movable parts carry about 40 px of extra overlap at joints; clean plates paint in what is behind them.

## Quality bar

Look for: deliberate composition, sophisticated colour relationships, consistent light (soft, from the upper
left), natural shadows, cohesive pattern, readable silhouettes at phone size, cultural accuracy.

Reject: generic cartoon animals, clip art, emoji style, simplistic geometric animals, flat primitive shapes,
neon gradients, generic AI fantasy, oversaturation, gold glitter, chaotic composition, decorative lettering,
watermarks, any text at all.

## Respect

- No deity or devotional figure appears in any reveal. Pichwai is used for its gardens, ponds, cows and peacocks.
- Sacred objects (conch, manuscripts, doors) are never torn, burned, broken or treated as prizes.
- No sacred symbols as decoration (Om, swastika, yantras).
- No copying of identifiable contemporary artists (especially Gond and Madhubani painters) or of franchise
  packaging (the Wisdom Pack is original).
- No fabricated historical writing: manuscript leaves are blank or abstractly bordered.
- No random rarity or paid tiers: every reveal is equally available to everyone.

## Motion language

Modest and beautifully executed beats ambitious and seamed. Motion follows the finger, eases in and out, and
settles. Tier 3 effects (water, light, dust, ripples, petals) are built in Rive and support the painting; they
never replace the illustrated subject. Total time from first touch to readable quote: 2-4 s.
