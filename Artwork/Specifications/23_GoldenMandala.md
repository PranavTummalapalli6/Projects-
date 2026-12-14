# 23 — Golden Mandala

Identifier `23_golden_mandala` · RevealKind `.goldenMandala` · Rive file `golden_mandala.riv`, artboard `GoldenMandala`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Geometric ornament

## Historical and cultural inspiration

Indian geometric and floral ornament from architecture and textiles. It is a non-religious design: no specific yantra, sacred syllable or deity symbol.

## Creative direction

Concentric rings of refined gold-on-indigo floral geometry; the outer ring turns and locks into alignment, then the centre opens.

## Colour palette

| Role | Hex |
|---|---|
| Antique gold | `#DFC28A` |
| Indigo | `#24365E` |
| Deep maroon | `#792E35` |
| Warm ivory | `#F5EAD6` |
| Forest green | `#183E36` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Mandala centred (512, 768), outer radius 470 px.
- Three rings; centre (radius 260) opens for the quote.

## Safe text area

x 272-752, y 528-1008 (480 x 480 px), centre (512, 768). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Turn the outer ring (snaps into place when close). Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: slow rotation.
- 0-100%: outer ring rotates with the finger; snaps at 85%.
- Reveal: centre petals open.
- Quote appears at the centre.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `mandala_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `mandala_ring_outer.png` | 2 | Outer ring alone. | Transparent | (512, 768) | Rotates. |
| `mandala_ring_middle.png` | 2 | Middle ring alone. | Transparent | (512, 768) | Counter-rotates. |
| `mandala_center_petals.png` | 2 | Closed centre petals. | Transparent | (512, 768) | Open (scale out). |

Programmatic (Tier 3, Rive or SwiftUI): Snap glint; Glow.

## Layer order (front to back)

1. `mandala_center_petals`
2. `mandala_ring_middle`
3. `mandala_ring_outer`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/23_golden_mandala/`.

### Step 1 — master concept → `mandala_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Geometric ornament. Indian geometric and floral ornament from architecture and textiles. It is a non-religious design: no specific yantra, sacred syllable or deity symbol. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: Concentric rings of refined gold-on-indigo floral geometry; the outer ring turns and locks into alignment, then the centre opens.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Mandala centred (512, 768), outer radius 470 px. Three rings; centre (radius 260) opens for the quote.

KEEP CLEAR: the rectangle from x 272 to 752 and y 528 to 1008 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Antique gold #DFC28A, Indigo #24365E, Deep maroon #792E35, Warm ivory #F5EAD6, Forest green #183E36. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; Sri Yantra or other yantras; Om, swastika or other sacred marks.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `mandala_ring_outer.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Golden Mandala' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Outer ring alone. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `mandala_ring_middle.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Golden Mandala' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Middle ring alone. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `mandala_center_petals.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Golden Mandala' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Closed centre petals. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/23_golden_mandala/mandala_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 23_golden_mandala` passes.
