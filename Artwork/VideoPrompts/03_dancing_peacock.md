# 03. Dancing Peacock

**Still already made:** skip to step 2 once Claude has cropped it.

Files: `peacock_still.png` → `peacock_for_video_9x16.png` → `peacock_reveal.mp4`

## Step 1: ChatGPT image

Already made at 2:3. Send `peacock_still.png` to Claude, who crops it to 9:16 as `peacock_for_video_9x16.png`. The prompt it was made from:

```text
Create a vertical portrait illustration exactly 1024 x 1536 pixels for a premium meditation app's daily reveal (it will be used as the FIRST FRAME of a short animated video).

STYLE: an original painting in the tradition of Pichwai. Pichwai are devotional cloth paintings from Nathdwara, Rajasthan, painted to hang behind the image of Shrinathji. Their gardens are dense with lotus, mango, plantain and peacocks, drawn with crisp outlines, flat jewel colours and gold detail. Bodh borrows only the garden vocabulary; no deity or devotional figure appears. It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, sophisticated colour, natural depth and a strong focal point — not stock art.

SUBJECT: A richly detailed Indian peacock in a Pichwai garden, its tail folded at first, then opening into a perfect symmetrical fan that frames the quote.

FIRST FRAME: paint the scene at the very start, before anything happens: the peacock standing with its long tail folded and trailing behind it.

COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas): Dark forest-green ground with a symmetrical Pichwai garden of plantain and mango trees at both sides (outside x 162-862 they may be cropped). Peacock standing on a low lotus platform, body centre (512, 1180), facing the viewer three-quarter, head about (512, 1010). Tail folded and trailing down-right at rest; the OPEN fan (component) spans a semicircle of radius about 420 px centred at (512, 1120), so its upper half frames the safe text area. Decorative flowering border at the bottom (y 1380-1536).

KEEP CLEAR: the rectangle from x 232 to 792 and y 420 to 940 must stay calm and low in detail (a soft continuous ground) because the app will place text there later. Do not put any text there yourself. Keep every important element between x 162 and x 862; the outer 162 px on each side may be cropped on phones, so fill them only with continuing background.

PALETTE: Peacock blue #1F5F6B, Lapis #2E4C8C, Forest green #183E36, Antique gold #DFC28A, Warm ivory #F5EAD6, Deep maroon #792E35, Plantain green #5C8A3A. Traditional, slightly muted pigments; never oversaturated.
LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.
PERSPECTIVE: one consistent viewpoint.

DO NOT INCLUDE: any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, clip-art or emoji style; generic fantasy AI aesthetics; Shrinathji, Krishna or any devotional figure; a gold glitter overlay.
```

## Step 2: Google Vids animation

Upload `peacock_for_video_9x16.png`, choose Portrait 9:16 and 6 seconds, paste the prompt below, then download the clip as `peacock_reveal.mp4` and send it to Claude.

```text
Animate this painting as a living Pichwai painting. It is the first frame: keep the exact painting in every frame — the same subject, colours, patterns, line work and brushwork. It must stay a flat hand-painted work: not 3D, not photographic, not cartoon.

Camera completely static: no zoom, pan, tilt or cuts.

0-2 s: the peacock lifts its tail; the feathers begin to rise. Smooth and continuous.
2-4.5 s: the tail opens into a full symmetrical fan, quivers once and its eyes shimmer; a few petals drift down.
4.5-6 s: everything settles: the open fan holds still above the peacock. The last second is an almost motionless painting.

At the end, the area from about 18% to 82% of the width and 27% to 61% of the height (measured from the top left) must be calm, plain and empty, because an app places text there. Keep the painting's layout, and any painted border or frame, exactly where they are.

Do not add text, letters, numerals, logos, new borders, lens flares, camera shake, or people or animals that are not in the painting.
```
