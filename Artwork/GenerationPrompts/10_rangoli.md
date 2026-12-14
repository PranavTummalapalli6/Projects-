# Rangoli — prompts in order

Save every image into `Artwork/Generated/10_rangoli/` with the exact filename.

## 1. `rangoli_concept.png` (no reference image)

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be animated later, so keep shapes clean and separable).

STYLE: an original painting in the tradition of Rangoli and kolam. Rangoli (coloured powders, across India) and kolam (rice-flour lines around a dot grid, Tamil Nadu) are drawn on thresholds each morning. Patterns are symmetrical, flowing and ephemeral; the reveal completes one for the user. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A floral rangoli drawn in coloured powder on a terracotta floor, with a white kolam line weaving through a dot grid.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Terracotta floor seen from directly above. Rangoli: circular, radius about 440 px, centred (512, 760); its open centre (radius 280) is the quote area. Kolam dots visible across the whole floor.

KEEP CLEAR: the rectangle from x 262 to 762 and y 520 to 1000 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Floor terracotta #A65A3A, Rice white #F5EAD6, Marigold #E0A030, Rose #C8566B, Leaf green #5C8A3A, Indigo #24365E. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; religious symbols such as Om or swastika used as decoration.
```

Stop and send it for review before continuing.

## 2. `rangoli_background.png` (upload the approved concept)

```text
Using the uploaded image (the approved Bodh 'Rangoli' master concept) as the exact reference, produce the SAME image at the same size (1024 x 1536) with these changes only: Floor with kolam dots only. Remove the rangoli; keep the dot grid. Keep every other pixel identical in position, scale, colour and brushwork. The result must look complete and natural with nothing missing.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```

## 3. `rangoli_rangoli_full.png` (upload the approved concept)

```text
Using the uploaded image (the approved Bodh 'Rangoli' master concept) as the exact reference, produce a new image of the same size (1024 x 1536) that contains ONLY this element: The completed rangoli ring with an EMPTY centre. Keep it in exactly the same position, scale, angle, colours, line weight and brushwork as in the reference.  Everything else must be fully transparent. If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics.
```
