# 16 — Banyan Tree

Identifier `16_banyan_tree` · RevealKind `.banyanTree` · Rive file `banyan_tree.riv`, artboard `BanyanTree`, view model `RevealVM`, state machine `Reveal`.

Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.

## Artistic tradition

Madhubani

## Historical and cultural inspiration

Madhubani (Mithila) painting from Bihar: double-line outlines filled with fine hatching, flat natural colours, trees of life full of birds and fish. Its tradition of bordered compartments gives the calm panel for the quote.

## Creative direction

A Madhubani banyan tree whose branches and aerial roots grow to frame a central panel.

## Colour palette

| Role | Hex |
|---|---|
| Lamp black | `#1E1E20` |
| Turmeric | `#E0A030` |
| Kumkum red | `#B03A2E` |
| Leaf green | `#3F7A3A` |
| Paper ivory | `#F5EAD6` |
| Indigo | `#24365E` |

## Composition (canvas pixels)

Canvas 1024 x 1536 (portrait, 2:3). Action-safe column x 162-862: phones crop the sides under cover fit.

- Ivory handmade-paper ground.
- Trunk base at (512, 1460).
- Branches arch over and roots hang down to frame a panel x 232-792, y 420-980.
- Birds and fish fill the edges.

## Safe text area

x 232-792, y 420-980 (560 x 560 px), centre (512, 700). Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; the artwork never contains words.

## Interaction

Trace the branches (any drag upward counts). Every reveal also has a Reveal button and Skip.

## Intended animation behaviour

- Idle: birds hop.
- 0-100%: branches extend; roots unfurl; leaves appear.
- Reveal: the canopy completes the frame.
- Quote appears in the panel.

## Camera and orientation

Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.

## Assets

Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved master on the same 1024 x 1536 canvas, so they line up by construction; the processing script trims them and records their offset. Tier 3 effects are built in Rive and never requested as images.

| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |
|---|---|---|---|---|---|
| `banyan_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |
| `banyan_background.png` | 2 | Paper ground with trunk only. | Opaque | — | Static. |
| `banyan_canopy.png` | 2 | Branches, roots and leaves framing an EMPTY panel. | Transparent | (512, 1300) | Revealed by a growth mask. |

Programmatic (Tier 3, Rive or SwiftUI): Growth mask; Birds.

## Layer order (front to back)

1. `banyan_canopy`
2. `banyan_background`

Programmatic effects sit between the layers they interact with.

## Anchor points and pivots

Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or hole shows at full rotation.

## Required visual consistency

Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. `validate_assets.py` compares every component's pixels with the master at the same position and flags drift.

## ChatGPT prompts

Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into `Artwork/Generated/16_banyan_tree/`.

### Step 1 — master concept → `banyan_concept.png`

No reference image. Ask for portrait orientation if offered.

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Madhubani. Madhubani (Mithila) painting from Bihar: double-line outlines filled with fine hatching, flat natural colours, trees of life full of birds and fish. Its tradition of bordered compartments gives the calm panel for the quote. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A Madhubani banyan tree whose branches and aerial roots grow to frame a central panel.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Ivory handmade-paper ground. Trunk base at (512, 1460). Branches arch over and roots hang down to frame a panel x 232-792, y 420-980. Birds and fish fill the edges.

KEEP CLEAR: the rectangle from x 232 to 792 and y 420 to 980 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Lamp black #1E1E20, Turmeric #E0A030, Kumkum red #B03A2E, Leaf green #3F7A3A, Paper ivory #F5EAD6, Indigo #24365E. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; filling the central panel.
```

Stop here. Send the image back for review; components are requested only after the master is approved.

### Step 2 — `banyan_background.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Banyan Tree' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Paper ground with trunk only.  Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

### Step 3 — `banyan_canopy.png`

Upload the approved master concept with this prompt (same conversation is best).

```text
Using the uploaded image (the approved Bodh 'Banyan Tree' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: Branches, roots and leaves framing an EMPTY panel. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## Reference image usage

- Steps 2 onward: upload `Artwork/Approved/16_banyan_tree/banyan_concept.png` (the approved master) as the reference.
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
- `python3 Scripts/ValidateAssets/validate_assets.py 16_banyan_tree` passes.
