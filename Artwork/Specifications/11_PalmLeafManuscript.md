# 11 — Palm-Leaf Manuscript

Identifier `11_palm_leaf_manuscript` · RevealKind `.palmLeafManuscript` · Rive file `palm_leaf_manuscript.riv`, artboard `PalmLeafManuscript`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Palm-leaf manuscript

## Historical and cultural inspiration

Palm-leaf manuscripts (tala-patra) of Odisha and South India: dried palm leaves incised with a stylus, inked with soot, strung on cord between painted wooden covers. Bodh must not fabricate historical writing: the leaves carry only abstract decorative borders, and the quote appears on a separate modern ivory panel.

## Creative direction

A bundle of palm leaves between painted wooden covers, tied with cord, which loosens and fans open downward.

## Colour palette

| Role | Hex |
|---|---|
| Palm leaf | `#D9C08A` |
| Aged edge | `#A8834A` |
| Wood maroon | `#792E35` |
| Cord red | `#9E2F2F` |
| Forest green | `#183E36` |
| Warm ivory | `#F5EAD6` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Dark forest-green cloth ground.
- Closed bundle horizontal, centred (512, 520), about 760 x 150 px.
- Leaves fan downward to y about 1200 when open; quote panel sits over the fanned leaves.

## Safe text area

x 202-822, y 640-1160 (620 x 520 px), centre (512, 900). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Swipe down to open the leaves. Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: the cord sways.
- 0-100%: the cord slackens and five leaves fan downward in turn.
- Reveal: an ivory panel settles over the leaves.
- Quote appears on the panel.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `manuscript_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `manuscript_background.png` | 2 | Cloth ground alone. | Opaque | — | Static. |
| `manuscript_covers.png` | 2 | The two painted wooden covers and the cord. | Transparent | (512, 520) | Top cover lifts slightly. |
| `manuscript_leaf.png` | 2 | One blank palm leaf with an abstract border, no writing. Reused five times. | Transparent | (160, 520) | Rotates downward around its left hole. |

Programmatic (Tier 3, Rive or SwiftUI): Cord sway; Dust motes; Panel fade.

## Layer order (front to back)

1. `manuscript_leaf`
2. `manuscript_covers`
3. `manuscript_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/11_palm_leaf_manuscript/`.

### Step 1 — master concept → `manuscript_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Palm-leaf manuscript. Palm-leaf manuscripts (tala-patra) of Odisha and South India: dried palm leaves incised with a stylus, inked with soot, strung on cord between painted wooden covers. Bodh must not fabricate historical writing: the leaves carry only abstract decorative borders, and the quote appears on a separate modern ivory panel. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A bundle of palm leaves between painted wooden covers, tied with cord, which loosens and fans open downward.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Dark forest-green cloth ground. Closed bundle horizontal, centred (512, 520), about 760 x 150 px. Leaves fan downward to y about 1200 when open; quote panel sits over the fanned leaves.

KEEP CLEAR: the rectangle from x 202 to 822 and y 640 to 1160 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Palm leaf #D9C08A, Aged edge #A8834A, Wood maroon #792E35, Cord red #9E2F2F, Forest green #183E36, Warm ivory #F5EAD6. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; any script, letters or pseudo-writing on the leaves; tearing or damaging the manuscript.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `manuscript_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Palm-Leaf Manuscript' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Cloth ground alone.  Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `manuscript_covers.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Palm-Leaf Manuscript' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The two painted wooden covers and the cord. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `manuscript_leaf.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Palm-Leaf Manuscript' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: One blank palm leaf with an abstract border, no writing. Reused five times. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Leaf must have NO letters or script-like marks. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/11_palm_leaf_manuscript/manuscript_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 11_palm_leaf_manuscript` passes.
