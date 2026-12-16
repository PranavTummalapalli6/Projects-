# 05 — Blooming Lotus

Identifier `05_blooming_lotus` · RevealKind `.bloomingLotus` · Rive file `blooming_lotus.riv`, artboard `BloomingLotus`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Pichwai

## Historical and cultural inspiration

The Kamal Talai (lotus pond) Pichwai from Nathdwara: a field of lotuses, buds and pads in a deep pond, with fish, ducks and bees, painted in flat jewel tones with gold. Bodh uses the pond alone, without devotional figures.

## Creative direction

A Pichwai lotus pond at night-blue water; one large central bud that blooms under a press-and-hold.

## Colour palette

| Role | Hex |
|---|---|
| Pond indigo | `#24365E` |
| Forest green | `#183E36` |
| Lotus pink | `#E3A1A8` |
| Petal ivory | `#F5EAD6` |
| Antique gold | `#DFC28A` |
| Pad green | `#4E7D4A` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Pond fills the canvas: lotus pads and small buds in rhythmic rows, denser towards the edges.
- Central bud: base (512, 1060), closed bud about 180 x 300 px.
- Fully open lotus (components) about 640 px wide centred (512, 900); its pale centre is the quote area.
- Calm water ring around the centre (radius about 380 px) kept low-detail.

## Safe text area

x 232-792, y 520-1080 (560 x 560 px), centre (512, 800). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Press and hold. Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: the bud sways; ripples drift.
- 0-100% (hold): three petal rings open in turn.
- Reveal: the centre glows softly; ripples spread.
- Quote appears over the glowing centre.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `lotus_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `lotus_background.png` | 2 | Pond without the central lotus. | Opaque | — | Static. |
| `lotus_bud.png` | 2 | The closed central bud and stem. | Transparent | (512, 1060) | Sways; fades as petals open. |
| `lotus_petals_outer.png` | 2 | Outer ring of 8 open petals around an empty centre. | Transparent | (512, 900) | Scales 0.3 to 1. |
| `lotus_petals_inner.png` | 2 | Inner ring of 6 open petals around an empty centre. | Transparent | (512, 900) | Scales 0.3 to 1 after the outer ring. |
| `lotus_center.png` | 2 | Golden seed-pod centre. | Transparent | (512, 900) | Fades in. |

Programmatic (Tier 3, Rive or SwiftUI): Ripples; Central glow; Drifting pollen.

## Layer order (front to back)

1. `lotus_center`
2. `lotus_petals_inner`
3. `lotus_petals_outer`
4. `lotus_bud`
5. `lotus_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/05_blooming_lotus/`.

### Step 1 — master concept → `lotus_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Pichwai. The Kamal Talai (lotus pond) Pichwai from Nathdwara: a field of lotuses, buds and pads in a deep pond, with fish, ducks and bees, painted in flat jewel tones with gold. Bodh uses the pond alone, without devotional figures. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A Pichwai lotus pond at night-blue water; one large central bud that blooms under a press-and-hold.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Pond fills the canvas: lotus pads and small buds in rhythmic rows, denser towards the edges. Central bud: base (512, 1060), closed bud about 180 x 300 px. Fully open lotus (components) about 640 px wide centred (512, 900); its pale centre is the quote area. Calm water ring around the centre (radius about 380 px) kept low-detail.

KEEP CLEAR: the rectangle from x 232 to 792 and y 520 to 1080 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Pond indigo #24365E, Forest green #183E36, Lotus pink #E3A1A8, Petal ivory #F5EAD6, Antique gold #DFC28A, Pad green #4E7D4A. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; devotional figures; cows (they belong to reveal 08).
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `lotus_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Blooming Lotus' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Pond without the central lotus. Remove the central bud; paint pads and water complete. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `lotus_bud.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Blooming Lotus' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The closed central bud and stem. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `lotus_petals_outer.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Blooming Lotus' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Outer ring of 8 open petals around an empty centre. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Draw as a fully open ring, centre empty and transparent. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 5 — `lotus_petals_inner.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Blooming Lotus' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Inner ring of 6 open petals around an empty centre. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Same style; centre empty. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 6 — `lotus_center.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Blooming Lotus' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Golden seed-pod centre. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/05_blooming_lotus/lotus_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 05_blooming_lotus` passes.
