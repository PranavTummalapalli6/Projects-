# 07 — Bengal Tiger

Identifier `07_bengal_tiger` · RevealKind `.bengalTiger` · Rive file `bengal_tiger.riv`, artboard `BengalTiger`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Gond

## Historical and cultural inspiration

Gond art of the Pardhan Gond community of Madhya Pradesh: animals and trees filled with signature patterns of dots, dashes, fish-scales and lines, in bright earth and leaf colours on plain grounds. The tiger must be an original drawing, not a copy of any living artist's work.

## Creative direction

A Gond-patterned tiger hidden behind a curtain of patterned forest leaves, emerging calm and watchful.

## Colour palette

| Role | Hex |
|---|---|
| Tiger saffron | `#D98A2B` |
| Earth red | `#A33E2B` |
| Leaf green | `#3F7A3A` |
| Forest green | `#183E36` |
| Ink black | `#1E1E20` |
| Warm ivory | `#F5EAD6` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Ivory ground with a few patterned trees.
- Tiger lying, three-quarter view, centre (512, 1150), head at (620, 1060).
- Foreground leaves: two dense patterned clusters that meet in the middle as a curtain, covering x 100-924, y 300-1350, with the tiger glimpsed between them.
- When the clusters part, the upper middle is open ivory ground for the quote.

## Safe text area

x 202-822, y 390-990 (620 x 600 px), centre (512, 690). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Swipe the leaves aside (horizontal drag). Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: leaves rustle.
- 0-100%: left and right leaf clusters slide apart with the finger.
- Reveal: the tiger lifts its head; its pattern ripples.
- Quote appears in the clearing.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `tiger_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `tiger_background.png` | 2 | Ground and trees without tiger or foreground leaves. | Opaque | — | Static. |
| `tiger_tiger.png` | 2 | The tiger alone. | Transparent | (620, 1060) | Breathing; head lift 4 degrees. |
| `tiger_leaves_left.png` | 2 | Left foreground leaf cluster. | Transparent | (100, 820) | Slides left up to 420 px. |
| `tiger_leaves_right.png` | 2 | Right foreground leaf cluster. | Transparent | (924, 820) | Slides right up to 420 px. |

Programmatic (Tier 3, Rive or SwiftUI): Leaf sway; Pattern shimmer (masked); Falling leaves.

## Layer order (front to back)

1. `tiger_leaves_right`
2. `tiger_leaves_left`
3. `tiger_tiger`
4. `tiger_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/07_bengal_tiger/`.

### Step 1 — master concept → `tiger_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Gond. Gond art of the Pardhan Gond community of Madhya Pradesh: animals and trees filled with signature patterns of dots, dashes, fish-scales and lines, in bright earth and leaf colours on plain grounds. The tiger must be an original drawing, not a copy of any living artist's work. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A Gond-patterned tiger hidden behind a curtain of patterned forest leaves, emerging calm and watchful.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Ivory ground with a few patterned trees. Tiger lying, three-quarter view, centre (512, 1150), head at (620, 1060). Foreground leaves: two dense patterned clusters that meet in the middle as a curtain, covering x 100-924, y 300-1350, with the tiger glimpsed between them. When the clusters part, the upper middle is open ivory ground for the quote.

KEEP CLEAR: the rectangle from x 202 to 822 and y 390 to 990 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Tiger saffron #D98A2B, Earth red #A33E2B, Leaf green #3F7A3A, Forest green #183E36, Ink black #1E1E20, Warm ivory #F5EAD6. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; aggressive or snarling poses; copying any named Gond artist.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `tiger_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Bengal Tiger' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Ground and trees without tiger or foreground leaves. Remove the tiger and front leaves; paint the ground complete. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `tiger_tiger.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Bengal Tiger' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The tiger alone. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `tiger_leaves_left.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Bengal Tiger' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Left foreground leaf cluster. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 5 — `tiger_leaves_right.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Bengal Tiger' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Right foreground leaf cluster. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/07_bengal_tiger/tiger_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 07_bengal_tiger` passes.
