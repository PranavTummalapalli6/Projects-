# 09 — Floating Diya

Identifier `09_floating_diya` · RevealKind `.floatingDiya` · Rive file `floating_diya.riv`, artboard `FloatingDiya`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Festival lamp

## Historical and cultural inspiration

The diya, a small clay oil lamp, is lit at Diwali and floated on rivers at evening prayers such as Dev Deepawali at Varanasi, often in leaf boats. The scene stays quiet and personal; no crowds or rituals are depicted.

## Creative direction

A single terracotta diya in a leaf boat on dark still water; holding lights it, and the light reveals painted details around it.

## Colour palette

| Role | Hex |
|---|---|
| Night water | `#0F1A24` |
| Indigo | `#24365E` |
| Terracotta | `#B5603E` |
| Flame saffron | `#F0B44A` |
| Antique gold | `#DFC28A` |
| Warm ivory | `#F5EAD6` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Very dark water and sky; faint ghats or steps only in silhouette at the top.
- Diya in a leaf boat at (512, 1180).
- Hidden details (marigolds floating, reflections) painted dark, revealed by light.
- Safe text area above the lamp.

## Safe text area

x 202-822, y 390-990 (620 x 600 px), centre (512, 690). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Press and hold to light the lamp. Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: tiny ripples.
- 0-100%: the wick catches; flame grows; light spreads in a widening radial mask.
- Reveal: full warm glow over the scene.
- Quote appears in the lit area.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `diya_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `diya_background_dark.png` | 2 | The full scene, unlit. | Opaque | — | Static. |
| `diya_background_lit.png` | 2 | The same scene lit warmly by the lamp. | Opaque | — | Revealed through a growing radial mask. |
| `diya_diya.png` | 2 | The diya and leaf boat alone, unlit. | Transparent | (512, 1180) | Bobs 4 px. |

Programmatic (Tier 3, Rive or SwiftUI): Flame (Rive vector, flicker); Radial light mask; Reflection shimmer.

## Layer order (front to back)

1. `diya_diya`
2. `diya_background_lit`
3. `diya_background_dark`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/09_floating_diya/`.

### Step 1 — master concept → `diya_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Festival lamp. The diya, a small clay oil lamp, is lit at Diwali and floated on rivers at evening prayers such as Dev Deepawali at Varanasi, often in leaf boats. The scene stays quiet and personal; no crowds or rituals are depicted. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A single terracotta diya in a leaf boat on dark still water; holding lights it, and the light reveals painted details around it.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Very dark water and sky; faint ghats or steps only in silhouette at the top. Diya in a leaf boat at (512, 1180). Hidden details (marigolds floating, reflections) painted dark, revealed by light. Safe text area above the lamp.

KEEP CLEAR: the rectangle from x 202 to 822 and y 390 to 990 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Night water #0F1A24, Indigo #24365E, Terracotta #B5603E, Flame saffron #F0B44A, Antique gold #DFC28A, Warm ivory #F5EAD6. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; people; fireworks.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `diya_background_dark.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Floating Diya' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The full scene, unlit. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `diya_background_lit.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Floating Diya' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The same scene lit warmly by the lamp. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Same composition; only the lighting changes. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `diya_diya.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Floating Diya' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The diya and leaf boat alone, unlit. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/09_floating_diya/diya_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 09_floating_diya` passes.
