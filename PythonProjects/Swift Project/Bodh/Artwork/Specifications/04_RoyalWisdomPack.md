# 04 — Royal Wisdom Pack

Identifier `04_wisdom_pack` · RevealKind `.wisdomPack` · Rive file `wisdom_pack.riv`, artboard `WisdomPack`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Royal textile ornament

## Historical and cultural inspiration

Mughal and Rajput court textiles: brocade, zardozi metal-thread embroidery and block-printed borders, used for gift wrappers (rumal) that covered precious offerings. The packet is a fictional, original object: not a copy of any trading-card or collectible packaging.

## Creative direction

A fictional royal packet wrapped in maroon brocade with an embossed gold seal along the top; opening it releases warm light and an illustrated wisdom card.

## Colour palette

| Role | Hex |
|---|---|
| Deep maroon | `#792E35` |
| Antique gold | `#DFC28A` |
| Indigo | `#24365E` |
| Warm ivory | `#F5EAD6` |
| Saffron | `#D99A3E` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Indigo velvet ground with faint block-printed buti motifs.
- Packet: upright rectangle centred (512, 760), about 560 x 820 px, slightly tilted 3 degrees; its front panel is plain, softly lit maroon brocade with only a faint all-over pattern, so it stays calm where the quote will sit, with the rich ornament kept to its borders and seal band.
- Tear strip / seal band: the top 120 px of the packet (y about 350-470).
- Wisdom card (component) rises from the packet to centre (512, 690), 520 x 640 px, blank ivory centre.

## Safe text area

x 262-762, y 420-960 (500 x 540 px), centre (512, 690). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Swipe across the top to open the seal. Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: the packet sways slightly; light glints on the gold.
- 0-100%: the seal band peels from left to right, following the finger.
- Reveal: light spills from the opening; the card rises and turns to face the viewer.
- Quote appears on the card's blank centre.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `wisdom_pack_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `wisdom_pack_background.png` | 2 | Velvet ground without the packet. | Opaque | — | Static. |
| `wisdom_pack_packet_front.png` | 2 | The packet without its seal band, top edge open. | Transparent | (512, 760) | Slight sway. |
| `wisdom_pack_seal.png` | 2 | The seal band alone. | Transparent | (232, 410) | Peels (rotates and slides) from left to right. |
| `wisdom_pack_card.png` | 2 | A wisdom card: ivory face with a refined gold ornamental border and a COMPLETELY BLANK centre (at least 440 x 540 px). | Transparent | (512, 690) | Rises 260 px and scales 0.8 to 1. |

Programmatic (Tier 3, Rive or SwiftUI): Interior light rays; A few warm particles; Seal peel shadow.

## Layer order (front to back)

1. `wisdom_pack_card`
2. `wisdom_pack_seal`
3. `wisdom_pack_packet_front`
4. `wisdom_pack_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/04_wisdom_pack/`.

### Step 1 — master concept → `wisdom_pack_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Royal textile ornament. Mughal and Rajput court textiles: brocade, zardozi metal-thread embroidery and block-printed borders, used for gift wrappers (rumal) that covered precious offerings. The packet is a fictional, original object: not a copy of any trading-card or collectible packaging. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A fictional royal packet wrapped in maroon brocade with an embossed gold seal along the top; opening it releases warm light and an illustrated wisdom card.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Indigo velvet ground with faint block-printed buti motifs. Packet: upright rectangle centred (512, 760), about 560 x 820 px, slightly tilted 3 degrees; its front panel is plain, softly lit maroon brocade with only a faint all-over pattern, so it stays calm where the quote will sit, with the rich ornament kept to its borders and seal band. Tear strip / seal band: the top 120 px of the packet (y about 350-470). Wisdom card (component) rises from the packet to centre (512, 690), 520 x 640 px, blank ivory centre.

KEEP CLEAR: the rectangle from x 262 to 762 and y 420 to 960 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Deep maroon #792E35, Antique gold #DFC28A, Indigo #24365E, Warm ivory #F5EAD6, Saffron #D99A3E. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; Pokemon or any trading-card branding; scripture, sacred symbols or sacred books being torn; rarity markings, stars or numbers.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `wisdom_pack_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Wisdom Pack' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Velvet ground without the packet. Remove the packet; paint the ground complete. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `wisdom_pack_packet_front.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Wisdom Pack' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The packet without its seal band, top edge open. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 4 — `wisdom_pack_seal.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Wisdom Pack' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The seal band alone. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. Include the full band, 40 px longer at each end. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 5 — `wisdom_pack_card.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Royal Wisdom Pack' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: A wisdom card: ivory face with a refined gold ornamental border and a COMPLETELY BLANK centre (at least 440 x 540 px). Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference. New element in the same style; the centre must stay blank: no text, no symbols. Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/04_wisdom_pack/wisdom_pack_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 04_wisdom_pack` passes.
