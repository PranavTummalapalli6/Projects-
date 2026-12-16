# Animation implementation plan

The phases follow the brief. A ✅ means done and verified; anything else is open.

## Phase 1 — Audit and integration ✅

- ✅ Audit (`ANIMATION_AUDIT.md`)
- ✅ Rive CLI 1.14.1 working on this Intel Mac, through Docker (`RIVE_SETUP.md`)
- ⏳ Rive agent skills: the owner types two `/plugin` commands (`RIVE_SETUP.md`)
- ✅ rive-ios 6.32.0 through SPM, pinned to that exact version
- ✅ Registry, contract, `RiveRevealController`, Canvas fallback
- ✅ App builds; tests run (`ANIMATION_TESTING.md`)

## Phase 2 — Artwork pipeline ✅

- ✅ Style bible, generation guide, asset requests, manifest JSON
- ✅ 24 specs plus a prompt file for each, generated from `Scripts/ProcessArtwork/reveal_art_directions.py`
- ✅ `process_artwork.py` (magenta key, despill, trim plus offsets, edge sheets)
- ✅ `validate_assets.py` (manifest, canvas, calm text area, transparency, fringe, alignment to the master)

## Phase 3 — Royal Elephant proof of concept (in progress)

1. ✅ Master concept prompt, component prompts, filenames, reference instructions, storyboard.
2. ✅ Technical scaffold: RML with the full contract, verified, quality-gate frames rendered.
3. ⏳ **Owner:** generate `elephant_concept.png` and send it back.
4. Review the master → corrections or approval → request the 5 components.
5. Process and validate the layers; replace the placeholders in the scene with `ImageAsset`s at the recorded
   offsets and pivots; mesh-deform the trunk; build water as vector paths.
6. Run the quality gate on the real art; compare it with the master; fix seams or simplify the motion.
7. ⏳ **Owner approval needed:** `rive login` + `--publish`. It uses 1 of the 50 free publishes and adds the
   splash.
8. Bundle `royal_elephant.riv`, set the status to `locallyTested`, run the app on the simulator, then on a
   device (haptics, frame rate, memory, splash behaviour).
9. Owner's visual approval → `visuallyApproved` → `productionReady`.

## Phase 4 — Flagships

Dancing Peacock → Royal Wisdom Pack → Banana Leaf → Blooming Lotus → Bengal Tiger. Each one is requested
only after the previous reveal passes its review. A shared scaffold generator will be extracted from the
elephant once the real-art version works.

## Phase 5 — Remaining 18

Batches of 3, in `RevealAnimationRegistry.buildOrder`.

## Phase 6 — QA

All 24 registered, every asset validated, interactions, visual review, device performance and memory,
accessibility, offline use, and a review of the free-plan limits.

## Phase 7 — Release

Builds, only approved assets bundled, branding documented, licensing reviewed, App Store screenshots
refreshed, final readiness assessment.
