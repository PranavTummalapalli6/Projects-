# Decisions
1. **SAM 2.1 prompted by body landmarks** instead of a clothing parser: the usual parsers are not licensed for commercial use. Cost: masks need choosing, and props can fool them.
2. **The Form copies the wearer's limb pose.** Forcing every photo into one stance smeared bent sleeves. Proportions, framing and figure stay standard; legs move only slightly.
3. **Only photographed pixels are drawn.** Hidden sleeves stay bare and are noted. No generative fill.
4. **One warp for the whole outfit**, so hems and waistbands meet.
5. **Bottoms need a higher score than tops** (0.93 against 0.87): different people's plain jeans scored 0.93.
6. **Automatic matches never become reference looks** until the person confirms them, so one mistake cannot spread.
7. **Wear counts are derived** from outfit links per local day, never stored.
8. **Renders are saved as made**, so old outfits never change when the renderer improves.
9. **JSON and image files, not SwiftData, in Phase 0**: the rules are plain values and fully testable. Revisit in Phase 1.
10. **iOS 17 minimum**: needed for the Core ML and SwiftUI features used. Only an iPhone 15 Pro has been measured.
11. **Models stay out of git** (GitHub's 100 MB file limit); a script fetches pinned versions.
12. **Launch self-check**: Core ML can be silently wrong on some processors, so every launch compares against known answers and falls back to a safer processor.
