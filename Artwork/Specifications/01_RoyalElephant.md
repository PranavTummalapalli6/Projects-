# 01 — Royal Elephant

Identifier `01_royal_elephant` · RevealKind `.royalElephant` · Rive file `royal_elephant.riv`, artboard `RoyalElephant`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Rajput miniature

## Historical and cultural inspiration

Rajput court painting from the Rajasthani kingdoms (Mewar, Bundi, Kota, Kishangarh), 16th-19th century. Bundi and Kota painters were celebrated for elephants: profile views, heavy grey bodies modelled with soft wash, richly embroidered caparisons (jhool), silver anklets and bells, flowering trees and stylised water. Flat, luminous grounds and fine single-hair-brush detail.

## Creative direction

A majestic royal elephant in strict profile, facing right, standing in a palace garden at dusk. Refined botanical decoration, a deep maroon and gold embroidered caparison, a lotus tank at its feet. Dignified and calm, never cartoonish.

## Colour palette

| Role | Hex |
|---|---|
| Forest green | `#183E36` |
| Antique gold | `#DFC28A` |
| Warm ivory | `#F5EAD6` |
| Deep maroon | `#792E35` |
| Indigo dusk | `#24365E` |
| Elephant grey | `#8E8A84` |
| Lotus pink | `#D98C8C` |
| Water blue | `#BFE3E8` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Sky: indigo deepening to forest green at the top; calm, low-detail wash over the safe text area (x 202-822, y 390-990).
- Palace pavilion with a scalloped arch: faint, at left behind the text area, under 15% contrast.
- Elephant: body centre about (450, 1220), about 520 px long; head centre about (650, 1120), facing right.
- Trunk: root at (724, 1170), hanging straight down to about (740, 1420) at rest, clear of the legs.
- Ear: front edge at (600, 1080), hanging over the shoulder.
- Lotus tank and grasses: foreground band y 1400-1536, overlapping the feet.
- Leave open sky between (812, 960) and the text area, with no branches there: the app animates water through it. Do not paint any water jets.

## Safe text area

x 212-772, y 300-850 (560 x 550 px), centre (492, 575). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Swipe upward along the trunk (forgiving: any upward drag counts). Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: slow breathing (body scale 1.5%) and a gentle ear sway.
- 0-100% swipe: the trunk curls upward, following the finger; droplets gather at the tip.
- Reveal: water arcs from the trunk and settles into a flowing frame around the safe text area.
- Native SwiftUI quote fades in inside the frame as the water settles.
- Reduce Motion: static final composition, frame already formed, quote fades in.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `elephant_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `elephant_background.png` | 2 | Clean plate: the full scene WITHOUT the trunk (keep the tusks, the head and the ear exactly as they are). | Opaque | — | Static; parallax up to 24 px on tilt. |
| `elephant_trunk.png` | 2 | The trunk alone, from 40 px inside the head down to the curled tip, WITHOUT the tusks. | Transparent | (750, 1050) | Rotates up to about -150 degrees around the root; mesh-deformed in Rive for the curl. |
| `elephant_ear.png` | 2 | The ear alone, with its gold ornament (optional layer: only for a gentle sway). | Transparent | (628, 960) | Sways +/- 4 degrees around where it joins the head. |

Programmatic (Tier 3, Rive or SwiftUI): Water droplets and arcs (Rive vector paths along a motion path); Soft ripples on the lotus tank; Idle breathing and ear sway; Dusk light shift on reveal.

## Layer order (front to back)

1. `elephant_ear`
2. `elephant_trunk`
3. `elephant_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/01_royal_elephant/`.

### Step 1 — master concept → `elephant_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Rajput miniature. Rajput court painting from the Rajasthani kingdoms (Mewar, Bundi, Kota, Kishangarh), 16th-19th century. Bundi and Kota painters were celebrated for elephants: profile views, heavy grey bodies modelled with soft wash, richly embroidered caparisons (jhool), silver anklets and bells, flowering trees and stylised water. Flat, luminous grounds and fine single-hair-brush detail. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A majestic royal elephant in strict profile, facing right, standing in a palace garden at dusk. Refined botanical decoration, a deep maroon and gold embroidered caparison, a lotus tank at its feet. Dignified and calm, never cartoonish.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Sky: indigo deepening to forest green at the top; calm, low-detail wash over the safe text area (x 202-822, y 390-990). Palace pavilion with a scalloped arch: faint, at left behind the text area, under 15% contrast. Elephant: body centre about (450, 1220), about 520 px long; head centre about (650, 1120), facing right. Trunk: root at (724, 1170), hanging straight down to about (740, 1420) at rest, clear of the legs. Ear: front edge at (600, 1080), hanging over the shoulder. Lotus tank and grasses: foreground band y 1400-1536, overlapping the feet. Leave open sky between (812, 960) and the text area, with no branches there: the app animates water through it. Do not paint any water jets.

KEEP CLEAR: the rectangle from x 212 to 772 and y 300 to 850 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Forest green #183E36, Antique gold #DFC28A, Warm ivory #F5EAD6, Deep maroon #792E35, Indigo dusk #24365E, Elephant grey #8E8A84, Lotus pink #D98C8C, Water blue #BFE3E8. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; mahouts, riders or howdahs with people; deities or religious figures; a raised trunk in the master (it must hang down at rest); tusks crossing the trunk path.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `elephant_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Elephant' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Clean plate: the full scene WITHOUT the trunk (keep the tusks, the head and the ear exactly as they are). Remove only the trunk, from where it leaves the head down to its curled tip, and paint the head, the jaw under the tusk and the background behind it complete in the same style, as if the elephant had no trunk. Keep both tusks. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `elephant_trunk.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Elephant' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The trunk alone, from 40 px inside the head down to the curled tip, WITHOUT the tusks. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Leave the tusks out completely and paint the trunk surface continuous where the tusk crossed it. Extend the top of the trunk about 40 px up into the head so the joint stays covered when it moves. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `elephant_ear.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Elephant' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The ear alone, with its gold ornament (optional layer: only for a gentle sway). Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Include the ear's full outline, also the part hidden behind the head ornaments. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/01_royal_elephant/elephant_concept.png` (the approved master) as the reference.
- Never upload photographs or other artists' work as references; they are not cleared for reuse.
- If a component drifts from the master, use the correction prompt below in the same conversation.

### Correction prompt (when a component does not match)

```text
This element does not match the uploaded reference exactly. Redo it so its outline, colours, line weight, scale and position on the 1024 x 1536 canvas are identical to the same element in the reference. Keep the background transparent (or flat #FF00FF). No text, no watermark, no border.
```

## Acceptance criteria

- Master: 1024 x 1536 PNG; no text, letters or watermark anywhere; subject inside x 162-862; safe text area calm; palette and tradition as above; reads clearly at phone size; the owner approves it.
- Components: same canvas size; transparent or flat #FF00FF background; clean edges with no halo on dark and light backgrounds; mean colour difference from the master under the validator's threshold; overlap at joints present.
- Clean plates: nothing missing or smeared where the moved parts were.
- `python3 Scripts/ValidateAssets/validate_assets.py 01_royal_elephant` passes.
