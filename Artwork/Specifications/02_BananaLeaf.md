# 02 — Banana Leaf

Identifier `02_banana_leaf` · RevealKind `.bananaLeaf` · Rive file `banana_leaf.riv`, artboard `BananaLeaf`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Indian botanical illustration

## Historical and cultural inspiration

Company-school botanical painting, made by Indian artists in the late 18th and 19th centuries (Calcutta, Lucknow, Tanjore): precise natural-history studies with luminous watercolour and fine veins on plain grounds. The banana leaf is also the traditional South Indian serving leaf, which gives the unfolding a warm, everyday familiarity.

## Creative direction

A single great banana leaf folded along its midrib, lying on warm sandstone in soft morning light; restrained, lush and precise.

## Colour palette

| Role | Hex |
|---|---|
| Leaf green | `#3F7A3A` |
| Young leaf | `#8DBA5B` |
| Forest green | `#183E36` |
| Sandstone | `#D6B98C` |
| Warm ivory | `#F5EAD6` |
| Antique gold | `#DFC28A` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Plain sandstone ground with a faint woven-mat texture.
- Folded leaf: midrib running vertically through x 512 from y 300 to y 1250; the folded leaf about 260 px wide.
- When unfolded (left and right halves) the leaf spans x 170-854, giving a calm open surface over the safe text area.
- A few jasmine buds near the stem at the bottom (about y 1300).

## Safe text area

x 202-822, y 390-990 (620 x 600 px), centre (512, 690). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Pinch outward, or swipe outward from the centre. Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: the folded leaf breathes slightly; light moves across the veins.
- 0-100%: the left and right halves open from the midrib, following the fingers; shadows shift.
- Reveal: the leaf lies flat; soft light settles on its surface.
- The quote appears on the leaf's surface in ivory or deep ink with a soft backing for contrast.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `banana_leaf_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `banana_leaf_background.png` | 2 | Sandstone ground and jasmine buds without the leaf. | Opaque | — | Static. |
| `banana_leaf_leaf_left.png` | 2 | Left half of the OPEN leaf (as if unfolded), midrib edge at x 512. | Transparent | (512, 775) | Scales from 0.2 to 1 horizontally from the midrib (mesh in Rive for the curl). |
| `banana_leaf_leaf_right.png` | 2 | Right half of the OPEN leaf, midrib edge at x 512. | Transparent | (512, 775) | Mirror of leaf_left. |
| `banana_leaf_midrib.png` | 2 | The midrib and stem alone. | Transparent | (512, 1250) | Static; sits on top of both halves. |

Programmatic (Tier 3, Rive or SwiftUI): Moving light across veins (gradient mask); Soft shadow under each half; Dew glints.

## Layer order (front to back)

1. `banana_leaf_midrib`
2. `banana_leaf_leaf_right`
3. `banana_leaf_leaf_left`
4. `banana_leaf_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/02_banana_leaf/`.

### Step 1 — master concept → `banana_leaf_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Indian botanical illustration. Company-school botanical painting, made by Indian artists in the late 18th and 19th centuries (Calcutta, Lucknow, Tanjore): precise natural-history studies with luminous watercolour and fine veins on plain grounds. The banana leaf is also the traditional South Indian serving leaf, which gives the unfolding a warm, everyday familiarity. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A single great banana leaf folded along its midrib, lying on warm sandstone in soft morning light; restrained, lush and precise.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Plain sandstone ground with a faint woven-mat texture. Folded leaf: midrib running vertically through x 512 from y 300 to y 1250; the folded leaf about 260 px wide. When unfolded (left and right halves) the leaf spans x 170-854, giving a calm open surface over the safe text area. A few jasmine buds near the stem at the bottom (about y 1300).

KEEP CLEAR: the rectangle from x 202 to 822 and y 390 to 990 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Leaf green #3F7A3A, Young leaf #8DBA5B, Forest green #183E36, Sandstone #D6B98C, Warm ivory #F5EAD6, Antique gold #DFC28A. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; food on the leaf; cutlery or plates; hands.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `banana_leaf_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Banana Leaf' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Sandstone ground and jasmine buds without the leaf. Remove the leaf entirely and paint the ground complete. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `banana_leaf_leaf_left.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Banana Leaf' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Left half of the OPEN leaf (as if unfolded), midrib edge at x 512. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Draw the left half as it would look fully opened flat, matching the master's colours and veins. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `banana_leaf_leaf_right.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Banana Leaf' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Right half of the OPEN leaf, midrib edge at x 512. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Draw the right half fully opened flat. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 5 — `banana_leaf_midrib.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Banana Leaf' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The midrib and stem alone. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/02_banana_leaf/banana_leaf_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 02_banana_leaf` passes.
