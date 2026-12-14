# Animation architecture

> ChatGPT creates the art. Rive brings the art to life. SwiftUI delivers the experience.

## Pieces (named to fit the existing code)

| Brief's concept | Bodh type | File |
|---|---|---|
| RevealExperience / RevealConfiguration | `RevealKind` (24 cases with title, tradition, interaction, prompt and emblem) | `Packages/BodhKit/.../RevealKind.swift` |
| RevealRegistry / RevealAssetManifest | `RevealAnimationRegistry`, `RevealAnimationEntry`, `AnimationProductionStatus` | `Packages/BodhKit/.../RevealAnimationRegistry.swift` |
| Rive interaction contract | `RevealContract` (property names, 0-100 mapping) | same file |
| RevealCoordinator | `RevealStage` (gestures, haptics, sound, Skip/Reveal, quote) | `Bodh/RevealEngine/RevealStage.swift` |
| RevealState / RevealCompletionService | `RevealStateMachine` (fires once) and the ledger, through `onRevealed` | `RevealStateMachine.swift`, `BodhKit/Ledger.swift` |
| RiveRevealRenderer | `RiveRevealController` + `RiveRevealCanvas` | `Bodh/RevealEngine/RiveRevealController.swift` |
| Fallback renderer | `RevealArt.draw`, the procedural Canvas scenes | `RevealArt.swift`, `RevealExperiences/` |
| RevealSelectionService | `AssignmentEngine` (per-user seed, shuffle bag of 24) | `BodhKit/AssignmentEngine.swift` |
| Haptic, Motion and Audio services | unchanged | `Bodh/Services/` |

Rive is a second renderer behind the same stage, not a second engine. Gestures, accessibility, persistence and
selection are shared by all 24 reveals, whichever renderer draws them.

## State model

```
Loading ─► Idle ─► Interacting ─► Revealing ─► QuoteVisible / Completed
   │                                                    │
   └─ load fails ─► Canvas fallback (same stage)        Reset: replay opens a fresh stage
```

| Brief's state | Where it lives |
|---|---|
| Loading | `RiveRevealController.state == .loading`; the Canvas scene draws meanwhile |
| Idle | `RevealStateMachine.phase == .ready`; in Rive, the idle layer (breathing, ear sway) |
| Interacting | `.interacting`; `interactionProgress` follows the finger |
| Revealing | `.revealing`; `revealRequested = true` plays the reveal timeline |
| QuoteVisible / Completed | `.completed`; the SwiftUI quote card shows |
| Reset | replay creates a new `RevealStage`; `RiveRevealController.reset()` also exists |

## Completion: exactly once, independent of playback

1. The gesture drives `RevealStateMachine.advance(to:)`. `beginReveal()` returns `true` **once** (tracked by
   `didFire`) when any of these happens: progress reaches 0.92, the finger lifts past 0.6, or Reveal or Skip
   is pressed.
2. That single `true` calls `onRevealed()`, which saves the completion to the ledger **before** any animation
   plays. Closing the app mid-animation cannot lose it.
3. The same call sends `revealRequested` to Rive once. `requestReveal()` is idempotent (`revealSent`).
4. The quote appears after a fixed delay: 1.25 s, or 0.15 s under Reduce Motion. This matches the reveal
   timeline (72 frames at 60 fps = 1.2 s).
5. The optional `revealCompleted` output is observed through `valueStream`, but nothing depends on it. A file
   without it, or a broken file, cannot stop the quote from appearing.
6. Backgrounding during the reveal calls `finish()`; the completion was already saved.

## Data-binding contract (view model `RevealVM`, state machine `Reveal`)

| Property | Type | Direction | Meaning |
|---|---|---|---|
| `interactionProgress` | Number 0-100 | app → file | Gesture progress. 0-1 is multiplied by 100 because Rive blend weights run 0-100 |
| `revealRequested` | Boolean | app → file | Set once, at the threshold |
| `reducedMotion` | Boolean | app → file | Jumps to the final state and stops idle motion. Skip also sets it |
| `tiltX`, `tiltY` | Number -1 to 1 | app → file | Optional parallax; sent only when motion is on |
| `quoteShouldAppear` | Boolean | file → app | Optional, informational |
| `revealCompleted` | Boolean | file → app | Optional, informational |

The app uses only APIs that exist in rive-ios 6.32.0, checked against its `.swiftinterface`:

- `ViewModelInstance.setValue(of: NumberProperty/BoolProperty, to:)`
- `valueStream(of: BoolProperty)`

The new runtime has no state-machine input or event API, so view-model properties take the place of the
brief's "inputs" and "events". Inside the file, the state machine reads them with `BlendState1DViewModel`
(progress) and `TransitionViewModelCondition` (booleans), as the CLI docs specify. The Royal Elephant scaffold
proves the whole chain in the CLI (`Animations/Previews/royal_elephant_scaffold/`).

## Choosing the renderer

`RevealAnimationRegistry.shouldUseRive(for:resourceExists:allowUnapprovedPreview:)` decides as follows:

- No bundled `.riv`: Canvas.
- Status below `productionReady`: Canvas in Release.
- In Debug, setting `BODH_RIVE_PREVIEW=1` lets a reveal at `implemented` or later play for review.

Any load error (corrupt file, missing artboard or missing view model) sets `.failed`, is logged through
`RiveLog`, and the Canvas scene draws. The Rive view never receives touches (`allowsHitTesting(false)`), so one
SwiftUI gesture layer serves both renderers.

## The quote

The quote is always native SwiftUI (`QuoteCardView`). It supports Dynamic Type, takes VoiceOver focus with an
announcement, and scrolls for long quotes. It is now centred vertically, which lines it up with each spec's
safe text area around the canvas centre. No quote, scripture or lettering ever goes into a `.riv` or an image.

## Loading and memory

Only the current reveal's file is loaded (`.task(id: kind)`), and it is released when the stage disappears
(`unload()`). Approved `.riv` files will live in `Resources/Animations/`; only approved files are added to the
app target.
