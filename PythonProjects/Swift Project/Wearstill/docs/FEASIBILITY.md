# Phase 0 feasibility report
24 December 2026. iPhone 15 Pro, iOS 26.6.2, Release build. Photos: 54 openly licensed Wikimedia Commons pictures, mostly concerts and street scenes. None are of the owner.

## Verdict
**Phase 1 should wait for one more test.** Speed, privacy, cost and the correction flow are proven. Recognition across different days has not been tested at all, and The Form falls short of its target on these photos. Both need the owner's own clothes, photographed the way the app will be used.

| Target | Result | Met? |
|---|---|---|
| End to end in 5 s or less on an iPhone | median 1.32 s, slowest 1.40 s (49 photos) | **Yes** |
| 95% of automatic matches right | 5 of 5 right; far too few to claim 95% | **Not proven** |
| 90% of repeats in the top 3 | 17 of 19 ranked (89%); the app actually offered 16 of 19 (84%). Same-event photos only | **No**, close |
| 60% of repeats matched automatically | 5 of 19 (26%) | **No** |
| 80% of supported outfits look right | 7 of 37 pass, 4 borderline, 26 fail | **No** on these photos |

The recognition limits were chosen using these same photos, so real results will probably be lower.

## What works
- Everything runs on the phone: no server, account or running cost. Peak memory 434 MB.
- Clear, upright photos give convincing figures with the real print, colour and folds.
- The app asks instead of guessing. On these photos it made no wrong automatic match.
- Corrections work: choose another piece, split, merge, rename, delete. Wear counts follow, and a wrong automatic match never teaches the app.

## What does not
- **The app misses most of its own bad renders.** It labelled 6 of the 26 failures "Approximate" and presented the other 20 as normal.
- Hands, microphones, guitars, bags and long hair across clothing cut holes in it or get included.
- A top under an open jacket is often lost or torn. Long coats, seated and bent poses fail.
- Plain jeans from different people look almost identical to the models (0.93), so bottoms were never matched automatically.
- It asks too often: 44 of the 59 garments that had no match still drew a question.
- No person was found in 5 head-and-shoulders close-ups.
- Shoes, hats, bags and jewellery are not handled.

## Supported for now
One person, standing, facing or turned away, shoulders to ankles visible, arms clear of the body: T-shirts, sweatshirts, hoodies, closed jackets, jeans, trousers, joggers, shorts, leggings. Skirts and open jackets partly. Dresses are in the code but were not tested.

## The test that decides Phase 1
Photograph 8 to 10 garments, each worn on at least 3 different days, in different light. Include two similar dark tops and two similar pairs of jeans. Stand full length with arms slightly away from the body. Then freeze the limits, and score matching and The Form on photos not used for tuning.

If that misses the targets, the next steps are, in order: a better check of render quality, more reference looks per garment, then a small matcher trained on licensed data.

## Not checked
Other iPhone models, battery and heat over long use, the camera screen with a person in front of it, VoiceOver by ear, very large wardrobes, and formal trademark or App Store name availability.
