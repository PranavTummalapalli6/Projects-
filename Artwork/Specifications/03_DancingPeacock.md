# 03 — Dancing Peacock

Identifier `03_dancing_peacock` · RevealKind `.dancingPeacock` · Rive file `dancing_peacock.riv`, artboard `DancingPeacock`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Pichwai

## Historical and cultural inspiration

Pichwai are devotional cloth paintings from Nathdwara, Rajasthan, painted to hang behind the image of Shrinathji. Their gardens are dense with lotus, mango, plantain and peacocks, drawn with crisp outlines, flat jewel colours and gold detail. Bodh borrows only the garden vocabulary; no deity or devotional figure appears.

## Creative direction

A richly detailed Indian peacock in a Pichwai garden, its tail folded at first, then opening into a perfect symmetrical fan that frames the quote.

## Colour palette

| Role | Hex |
|---|---|
| Peacock blue | `#1F5F6B` |
| Lapis | `#2E4C8C` |
| Forest green | `#183E36` |
| Antique gold | `#DFC28A` |
| Warm ivory | `#F5EAD6` |
| Deep maroon | `#792E35` |
| Plantain green | `#5C8A3A` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Dark forest-green ground with a symmetrical Pichwai garden of plantain and mango trees at both sides (outside x 162-862 they may be cropped).
- Peacock standing on a low lotus platform, body centre (512, 1180), facing the viewer three-quarter, head about (512, 1010).
- Tail folded and trailing down-right at rest; the OPEN fan (component) spans a semicircle of radius about 420 px centred at (512, 1120), so its upper half frames the safe text area.
- Decorative flowering border at the bottom (y 1380-1536).

## Safe text area

x 232-792, y 420-940 (560 x 520 px), centre (512, 680). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Drag upward. Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: the head turns slightly; the crest trembles.
- 0-100%: five feather groups rotate up from the folded tail into a fan, each a little later than the last.
- Reveal: the fan completes, eyes shimmer once.
- Quote appears inside the fan's arc.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `peacock_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `peacock_background.png` | 2 | Garden without the peacock and without its tail. | Opaque | — | Static. |
| `peacock_body.png` | 2 | Peacock body, head, crest and legs, without any tail feathers. | Transparent | (512, 1180) | Head bob +/- 3 degrees. |
| `peacock_feather_group.png` | 2 | ONE wedge-shaped group of about 9 overlapping tail feathers with eyes, pointing straight up, base at the bottom centre. Reused 5 times at different angles. | Transparent | (512, 1120) | Rotates from -170 to its fan angle. |
| `peacock_foreground.png` | 2 | Flowering border at the bottom. | Transparent | — | Static. |

Programmatic (Tier 3, Rive or SwiftUI): Feather-eye shimmer (Rive gradient); Falling petals; Fan opening stagger.

## Layer order (front to back)

1. `peacock_foreground`
2. `peacock_feather_group`
3. `peacock_body`
4. `peacock_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/03_dancing_peacock/`.

### Step 1 — master concept → `peacock_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Pichwai. Pichwai are devotional cloth paintings from Nathdwara, Rajasthan, painted to hang behind the image of Shrinathji. Their gardens are dense with lotus, mango, plantain and peacocks, drawn with crisp outlines, flat jewel colours and gold detail. Bodh borrows only the garden vocabulary; no deity or devotional figure appears. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A richly detailed Indian peacock in a Pichwai garden, its tail folded at first, then opening into a perfect symmetrical fan that frames the quote.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Dark forest-green ground with a symmetrical Pichwai garden of plantain and mango trees at both sides (outside x 162-862 they may be cropped). Peacock standing on a low lotus platform, body centre (512, 1180), facing the viewer three-quarter, head about (512, 1010). Tail folded and trailing down-right at rest; the OPEN fan (component) spans a semicircle of radius about 420 px centred at (512, 1120), so its upper half frames the safe text area. Decorative flowering border at the bottom (y 1380-1536).

KEEP CLEAR: the rectangle from x 232 to 792 and y 420 to 940 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Peacock blue #1F5F6B, Lapis #2E4C8C, Forest green #183E36, Antique gold #DFC28A, Warm ivory #F5EAD6, Deep maroon #792E35, Plantain green #5C8A3A. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; Shrinathji, Krishna or any devotional figure; a gold glitter overlay.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `peacock_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Dancing Peacock' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Garden without the peacock and without its tail. Remove the peacock and tail; paint the garden complete. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `peacock_body.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Dancing Peacock' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Peacock body, head, crest and legs, without any tail feathers. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `peacock_feather_group.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Dancing Peacock' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: ONE wedge-shaped group of about 9 overlapping tail feathers with eyes, pointing straight up, base at the bottom centre. Reused 5 times at different angles. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Draw it on its own, pointing straight up, base centred at (512, 1120); same feather style as the master. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 5 — `peacock_foreground.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Dancing Peacock' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Flowering border at the bottom. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/03_dancing_peacock/peacock_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 03_dancing_peacock` passes.
