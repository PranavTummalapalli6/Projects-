# 02. Banana Leaf

**Still already made:** skip to step 2 once Claude has cropped it.

Files: `banana_leaf_still.png` → `banana_leaf_for_video_9x16.png` → `banana_leaf_reveal.mp4`

## Step 1: ChatGPT image

Already made at 2:3. Send `banana_leaf_still.png` to Claude, who crops it to 9:16 as `banana_leaf_for_video_9x16.png`. The prompt it was made from:

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be used as the FIRST FRAME of a short animated video).

STYLE: an original painting in the tradition of Indian botanical illustration. Company-school botanical painting, made by Indian artists in the late 18th and 19th centuries (Calcutta, Lucknow, Tanjore): precise natural-history studies with luminous watercolour and fine veins on plain grounds. The banana leaf is also the traditional South Indian serving leaf, which gives the unfolding a warm, everyday familiarity. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A single great banana leaf folded along its midrib, lying on warm sandstone in soft morning light; restrained, lush and precise.

FIRST FRAME: paint the scene at the very start, before anything happens: a single great banana leaf folded shut along its midrib, narrow and upright on the sandstone.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Plain sandstone ground with a faint woven-mat texture. Folded leaf: midrib running vertically through x 512 from y 300 to y 1250; the folded leaf about 260 px wide. When unfolded (left and right halves) the leaf spans x 170-854, giving a calm open surface over the safe text area. A few jasmine buds near the stem at the bottom (about y 1300).

KEEP CLEAR: the rectangle from x 202 to 822 and y 390 to 990 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Leaf green #3F7A3A, Young leaf #8DBA5B, Forest green #183E36, Sandstone #D6B98C, Warm ivory #F5EAD6, Antique gold #DFC28A. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent viewpoint.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; food on the leaf; cutlery or plates; hands.
```

## Step 2: Google Vids animation

Upload `banana_leaf_for_video_9x16.png`, choose Portrait 9:16 and 6 seconds, paste the prompt below, then download the clip as `banana_leaf_reveal.mp4` and send it to Claude.

```text
Animate this painting as a living Indian botanical illustration painting. It is the first frame: keep the exact painting in every frame — the same subject, colours, patterns, line work and brushwork. It must stay a flat hand-painted work: not 3D, not photographic, not cartoon.

Camera completely static: no zoom, pan, tilt or cuts.

0-2 s: the two halves of the leaf slowly open outward from the midrib like a book. Smooth and continuous.
2-4.5 s: the leaf lies fully open and flat; soft morning light glides across its veins and one dew drop glints.
4.5-6 s: everything settles: the open leaf rests still; the smooth centre of the leaf is plain and calm. The last second is an almost motionless painting.

At the end, the area from about 14% to 86% of the width and 25% to 64% of the height (measured from the top left) must be calm, plain and empty, because an app places text there. Keep the painting's layout, and any painted border or frame, exactly where they are.

Do not add text, letters, numerals, logos, new borders, lens flares, camera shake, or people or animals that are not in the painting.
```
