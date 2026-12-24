# Benchmarks (24 December 2026)
Pinned models are in `MODEL_LICENSES.md`. Raw output: `Evaluation/results/`.

## Speed: iPhone 15 Pro, iOS 26.6.2, Release, all processors
| Step | Median | 90th percentile | Slowest |
|---|---|---|---|
| Find person | 0.06 s | 0.06 | 0.07 |
| Cut out garments | 0.86 s | 0.90 | 0.95 |
| Recognise | 0.05 s | 0.07 | 0.07 |
| Dress The Form | 0.35 s | 0.37 | 0.38 |
| **Everything** | **1.32 s** | **1.36** | **1.40** |

49 of 54 photos processed. Peak memory 434 MB. App size 209 MB. An earlier run of the same day had a slowest photo of 2.21 s.

## Matching: 78 garments, 14 same pairs, 1543 different pairs
Computed on a Mac with the same models. Each garment was looked up among all the other photos. All repeats come from the same event, so light and styling barely change: this is an easy test for repeats.

| At the app's limits | Tops | Bottoms |
|---|---|---|
| Automatic, right | 5 | 0 |
| Automatic, wrong | 0 | 0 |
| Asked, right answer offered | 3 | 8 |
| Asked, right answer not offered or none exists | 26 | 20 |
| Called new, wrongly | 1 | 0 |
| Called new, rightly | 13 | 2 |

Separation (AUC) of the shipped blend: 0.966. With one shared limit of 0.88 there would be 2 wrong in 7 automatic matches, which is why bottoms have a stricter one.
Raising the "ask" limit from 0.64 to 0.72 would save 12 needless questions and lose 1 of 16 right suggestions. Left alone until different-day photos exist.

## The Form: visual checklist
Rules and per-photo scores: `Evaluation/public/render_scores.json`. Scored by eye by the developer, not independently.
Of 37 photos that produced a figure: 7 pass, 4 borderline, 26 fail. The app flagged 6 of the failures. Another 12 photos did not show shoulders and hips and fell back to the cut-out pieces.

## Tests
24 automated tests cover wear counts, corrections, matching rules, rendering and photo dates. The review, save, correct, merge, split and delete screens were driven by hand in the iPhone 16 Pro simulator with recorded analyses.
