# Animation audit (12 Dec 2026, before the artwork overhaul)

## What existed

- **24 reveals**, all drawn procedurally in SwiftUI `Canvas`: `RevealArt.draw(kind, in:size:state:)` in
  `Bodh/RevealExperiences/Experiences1-4.swift`. Each scene responds to `progress`, `time`, `tilt` and
  `touch`, and has a particle burst at the reveal.
- **Stage:** `RevealStage` maps gestures (drag up/down/across/outward, pinch, hold, taps, trace, rotate, tilt)
  to 0-1 progress through `DragTracker`. It also plays haptics and chimes, and offers Reveal and Skip buttons.
- **Completion:** `RevealStateMachine` fires once at 0.92 and auto-completes when the finger lifts past 0.6.
  Completion is saved through `onRevealed` before the closing animation plays.
- **Selection:** `AssignmentEngine` gives each user one reveal per local day, using a per-user seed and a
  shuffle bag of 24. Replays never change the reveal or the quote.
- **Services:** haptics (Core Haptics/UIKit), audio (synthesised chimes that respect the sound setting),
  motion (Core Motion, off under Reduce Motion).
- **Accessibility:** a Reveal button that is always visible, Skip, a VoiceOver hint, focus moving to the quote,
  an announcement, Reduce Motion handling, and a touch alternative for tilt.
- **Tests:** state machine (5), registry (1), and render tests that draw all 24 scenes at 0, 0.5 and 1.

## Quality assessment

The mechanics are solid and are kept. The **artwork is not at the brief's bar.** The scenes are built from
primitive vector shapes and gradients, which is exactly the brief's "avoid" list: simplistic geometric
animals, flat primitive shapes. They work as fallbacks, not as the premium library.

## Performance notes

- `TimelineView(.animation)` redraws the Canvas at up to 60 fps while a reveal is on screen. It pauses under
  Reduce Motion and after completion. No measurements on a device yet.
- Only one reveal exists at a time; nothing is preloaded.

## Gaps against the brief (all addressed or tracked)

| Gap | Resolution |
|---|---|
| No illustrated artwork | ChatGPT pipeline: 24 specs, prompts, processing, validation |
| No Rive | rive-ios 6.32.0 integrated; CLI tooling; Royal Elephant scaffold verified |
| No production-status tracking | `AnimationProductionStatus` registry; manifest JSON |
| Some traditions and interactions differed from the brief | Elephant → Rajput miniature, Peacock → Pichwai, Banana Leaf → Indian botanical, Wisdom Pack → royal textile; Flute → trace, Mango → swipe |
| Palette hex values differed | `BodhColor` and the AccentColor asset updated to the brief's anchors |
| Quote card top-aligned | Now centred vertically, over the safe text area |
