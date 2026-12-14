# Animation progress

Last updated 12 Dec 2026. This file is meant to let a new session resume without the owner repeating anything.
Read it with `ANIMATION_ARCHITECTURE.md`, `RIVE_SETUP.md` and `ARTWORK_ASSET_REQUESTS.md`.

## Status definitions

| Status | Meaning |
|---|---|
| Scaffolding | Spec and prompts written; no art |
| Awaiting art | The master concept has been requested from the owner |
| Awaiting approval | Art supplied; waiting for the owner's approval |
| Implemented | Rive scene built from approved art |
| Locally tested | Quality gate rendered; app tests run with the built `.riv` |
| Published | A `.riv` actually produced by `rive --publish` (owner-approved) |
| Visually approved | The owner approved it on a device |
| Production-ready | Bundled and allowed to replace Canvas in Release |

## Tracker

Columns: assets requested / supplied / validated / needing correction. Rive = Rive authoring.
SwiftUI = app integration. Visual = visual testing.

| # | Reveal | Status | Req | Sup | Val | Fix | Rive | SwiftUI | Visual |
|---|---|---|---|---|---|---|---|---|---|
| 01 | Royal Elephant | **Production-ready** (owner approved 12 Dec) | 4 | 3 | 3 | 3 local publishes (12 Dec) | Real-art scene, 0 errors/warnings | Plays in the app without the preview switch (simulator) | Real-art frames + simulator screenshots |
| 02 | Banana Leaf | Scaffolding | 0 | 0 | 0 | 0 | — | Canvas | — |
| 03 | Dancing Peacock | Scaffolding | 0 | 0 | 0 | 0 | — | Canvas | — |
| 04 | Royal Wisdom Pack | Scaffolding | 0 | 0 | 0 | 0 | — | Canvas | — |
| 05 | Blooming Lotus | Scaffolding | 0 | 0 | 0 | 0 | — | Canvas | — |
| 06-24 | the other 19 | Scaffolding | 0 | 0 | 0 | 0 | — | Canvas | — |

Every reveal currently plays its procedural Canvas version. That is the working fallback, and it is not
removed.

## Done (with evidence)

- **Rive CLI.** CLI 1.14.1 runs in Docker. `rive create`, `--verify`, `--screenshot` and `--data` were all
  exercised.
- **rive-ios.** rive-ios 6.32.0 resolved, built and tested on the iPhone 17 simulator (Intel, x86_64).
- **Royal Elephant, real art (12 Dec 2026).** Layers come from
  `Scripts/ProcessArtwork/prepare_royal_elephant.py` (plate, rescaled trunk, tusks cut out as a front
  layer; the supplied ear is unused because it does not match the plate). The trunk is an image mesh
  skinned to an 8-bone chain, driven by the swipe through five blended poses. Frames:
  `Animations/Previews/royal_elephant_art/`. Known limits: mid-swipe the trunk reaches x ~930
  (phones show up to about x 865) for part of the 25-75% range; no path for a 364 px trunk avoids
  this. The quote frame was moved to the plate's calm sky (212, 300, 772, 850). The background tilt
  exposes 12 px of backdrop at the far edges, outside what phones show. No `.riv` exists yet: that
  needs `rive login` and a publish (1 of 50 free per month, adds the Rive splash).
- **Royal Elephant in the app (12 Dec 2026).** Signed in to Rive (free workspace) and published
  locally 3 times (of 50 a month): the first showed the trunk leaving the phone's crop, so the
  painting is now shifted 72 px left inside the artboard (iPhone-only app; covers the SE crop too),
  the 25% pose was eased to remove a fold notch, and the frame sits at (232, 270, 792, 670).
  The tilt binding was removed: it moved the plate but not the trunk and tusks, which would open a
  gap at the joint. `Bodh/Resources/Animations/royal_elephant.riv` (440 KB) plays on the simulator
  with `BODH_RIVE_PREVIEW=1 BODH_FORCE_REVEAL=royalElephant` (Debug only). Registry status:
  `.published`; the App Store build keeps the old reveal until it is `.productionReady`.
  Owner approved it the same day: status `.productionReady`, so Release builds play it. The revealed
  Today and Share backdrop now uses the approved painting (`Backdrop_royalElephant`, 250 KB JPEG).
  Not yet seen: the Rive splash at load, and a real device.
- **Royal Elephant scaffold** (moved to `Animations/RiveSource/royal_elephant_scaffold/`). The scene verifies with 0 errors. The frames in
  `Animations/Previews/royal_elephant_scaffold/` show:
  - progress driving the trunk;
  - `revealRequested` playing the reveal;
  - `reducedMotion` jumping to the final state;
  - tilt moving the background.
- **Registry and controller.** Tests for both, plus completion and fallback tests (see `ANIMATION_TESTING.md`).
- **Artwork pipeline.** Specs, prompts, manifest, processing and validation tools (5/5 Python tests).
- **App size.** Measured; see `PERFORMANCE_REPORT.md`.

## Not done / known limitations

- No artwork has been generated or approved.
- No Bodh `.riv` exists. The CLI writes one only when signed in (`--publish`), so nothing has been published or
  exported.
- The splash-screen behaviour has not been observed (`RIVE_FREE_PLAN_LIMITATIONS.md`).
- Device-only checks have not been done: haptics, Core Motion, real frame rate and memory.
- The scaffold's quote-frame timing (1.2 s) is matched by a fixed delay in Swift, not driven by an output from
  the file.

## Owner actions

1. Generate `elephant_concept.png` from `Artwork/GenerationPrompts/01_royal_elephant.md` (prompt 1) and save
   it to `Artwork/Generated/01_royal_elephant/`.
2. Optional: install the Rive skills (`/plugin marketplace add rive-app/skills`, then
   `/plugin install rive@rive`).
3. Later, decide whether to approve `rive login` + `--publish`. It uses the free allowance and adds the splash.

## Next for Claude Code

Review the master against `Artwork/Specifications/01_RoyalElephant.md`. Then either write a correction prompt
or, once the owner approves, request the five components and update `ARTWORK_ASSET_REQUESTS.md` and the
manifest statuses (`generate_specs.py` preserves them).

## Decision, 12 Dec 2026: video route

The owner judged the Rive cut-out animation choppy and chose AI video instead: each reveal is one
ChatGPT still (first frame), animated in Google Vids (Veo, image-to-video, portrait 9:16). Vids allows
60 s of AI video per account per month, so clips are 6 s (8 s only if essential; none is).
- Elephant: 8 s clip received 12 Dec (`Artwork/Generated/01_royal_elephant/video/elephant_reveal_vids.mp4`,
  H.264 1080x1920, 30 fps, 3.4 MB, has an audio track, no visible watermark seen). The trunk passes the
  phone's right crop edge and the tusks gain gold bands by the end.
- Prompts: `Artwork/VideoPrompts/` from `Scripts/ProcessArtwork/generate_video_prompts.py`; stills are
  cropped to 9:16 by `prepare_video_still.py`. Index: `docs/VIDEO_PROMPTS_INDEX.md`.
- Budget: 23 x 6 s = 138 s. December has about 52 s left after the elephant (8 clips, no retries).
- Not built yet: the app's video player (gesture scrubs 0-2 s, rest plays, hold last frame, muted,
  Reduce Motion shows the last frame). The Rive elephant stays live until it is replaced and validated.

## 12 Dec 2026: Rive removed from the app

The owner judged the Vids clip better than the Rive elephant and asked to remove the Rive fallback. Reveals now play the video clip when one is bundled, otherwise the drawn Canvas scene. The rive-ios package is no longer linked. The Rive controller, its tests and fixtures, and `royal_elephant.riv` were moved to `Animations/RiveSource/app_archive/` (outside the build). The Rive sources and the BodhKit `RevealAnimationRegistry` status data are kept.

## 12 Dec 2026: stills painted at 9:16

ChatGPT now offers a 9:16 aspect ratio, so the 20 stills not yet made are requested at 9:16 and uploaded to Google Vids as they are, with no crop step. Their prompts give positions as percentages of the frame. Banana Leaf, Dancing Peacock and Royal Wisdom Pack were already made at 2:3 and are still cropped by `prepare_video_still.py`. Both prompts for every reveal are in `docs/VIDEO_PROMPTS_INDEX.md`.
