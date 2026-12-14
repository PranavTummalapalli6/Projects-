# Animation testing

These results are from runs on 12 Dec 2026: Xcode 26.6 on an Intel Mac, iPhone 17 simulator (iOS 26).
Only tests that actually ran are marked as passed.

## Results

| Suite | Command | Result |
|---|---|---|
| BodhKit (25 tests, including 8 `RevealAnimationRegistryTests`) | `swift test` in `Packages/BodhKit` | ✅ 25/25 passed |
| App unit tests (20, including 6 `RiveRevealControllerTests` and 2 `RevealCompletionTests`) | `xcodebuild test -only-testing:BodhTests` | ✅ 20/20 passed |
| Artwork pipeline (5) | `python3 -m unittest Scripts/ValidateAssets/test_pipeline.py` | ✅ 5/5 passed |
| Manifest validation | `python3 Scripts/ValidateAssets/validate_assets.py --all` | ✅ 0 errors, 0 warnings (no art supplied yet) |
| Rive scaffold | `rive.sh Animations/RiveSource/royal_elephant --verify` | ✅ 0 errors, 0 warnings |
| Quality-gate frames (scaffold) | `Scripts/GeneratePreviews/quality_gate.sh royal_elephant scaffold` | ✅ rendered; inspected visually (placeholders only) |
| UI tests (`BodhUITests`) | — | Not run this session |

## Coverage against the brief

| Brief item | Covered by | Status |
|---|---|---|
| Animation registry | `RevealAnimationRegistryTests` (24 entries, unique names, flagship order, status claims, fallback rules) | ✅ |
| Daily animation assignment | `AssignmentTests` (BodhKit), `RevealRegistryTests` | ✅ |
| Persistent completion / duplicate prevention | `RevealStateMachineTests`, `RevealCompletionTests` | ✅ |
| Replay | `testResetForReplay`, `testRevealRequestIsSentOnce` (reset) | ✅ |
| Missing animation asset | `testMissingFileFallsBack` | ✅ |
| Invalid asset / load failure | `testCorruptFileFailsWithoutCrashingAndFallsBack` | ✅ |
| Real `.riv` loads on the simulator | `testRealRiveFileLoadsOnThisSimulator` (MIT fixture from rive-ios) | ✅ |
| Unapproved file never plays in Release | `testUnapprovedRevealIsNotLoadedEvenWhenBundled` | ✅ |
| Resource cleanup | `unload()` checked in the real-file test | ✅ (state only; memory not measured) |
| Backgrounding | `testCompletionSurvivesBackgroundingAndNeverRepeats` | ✅ (logic level) |
| Skip | `testSkipCompletesOnce` | ✅ |
| Gesture progression | `testProgressNeverDecreases`, release thresholds | ✅ |
| Reduce Motion | Scaffold frame `reduced_motion_final.png` | Rive file ✅; in-app UI not automated |
| Contract names match the Rive file | `testContractNamesMatchTheRiveSource` | ✅ |
| Quote lengths / Dynamic Type | Existing UI tests and the scrolling card | Not re-run this session |
| Offline playback | Bundled files only, no network code in the Rive path | No Bodh `.riv` to test yet |
| Application termination | Completion is saved before the animation plays (`onRevealed`) | Logic covered; not run on a device |

## Needs a physical device

Haptics, Core Motion tilt, real frame rate, touch feel, memory (Instruments), and the Rive splash-screen
behaviour once a published `.riv` exists.

## Known gaps

- No Bodh `.riv` exists yet, so the Rive path has never played Bodh content. It was tested only with the
  fixture.
- The fixture `banana_leaf.riv` is a rive-ios test file renamed for the loader. It lives in the test bundle
  only (`BodhTests/RiveFixtures/README.md`).
