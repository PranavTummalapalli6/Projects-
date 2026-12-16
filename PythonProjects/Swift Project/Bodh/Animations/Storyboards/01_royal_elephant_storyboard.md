# Royal Elephant — storyboard

The frames below are **temporary structural diagrams** rendered by the Rive CLI from the technical scaffold
(`Animations/RiveSource/royal_elephant`, placeholder geometry). They fix motion, timing and layout only.
They are **not production artwork** and must never be shipped or described as approved. Once the master concept
is approved, the same frames are re-rendered from the real layers with
`Scripts/GeneratePreviews/quality_gate.sh royal_elephant art`.

Canvas 1024 x 1536. Contact sheet: `Animations/Previews/royal_elephant_scaffold/contact_sheet.png`.

| # | Moment | Scaffold frame | What happens | Timing |
|---|---|---|---|---|
| 1 | Initial idle composition | `progress_000.png` | Elephant in profile facing right, trunk hanging at rest from the root (724, 1170). Breathing (body scale 1.5%, 3 s loop) and a slow ear sway. Prompt "Swipe up along the trunk", Reveal and Skip buttons below. | Until touch |
| 2 | Beginning of the upward swipe | `progress_025.png` | Trunk lifts with the finger (blend weight 25). Light haptic on touch-down; droplets start gathering at the tip, still faint. | Follows finger |
| 3 | Trunk movement | `progress_075.png` | Trunk curls upward towards the tip position (812, 960). Progress haptics at 25/50/75%. | Follows finger |
| 4 | Water emergence | `progress_100.png` | At the 0.92 threshold (or on release past 60%) the reveal fires once: completion is saved, success haptic, `revealRequested = true`. Droplets burst from the tip. | 0 - 0.3 s |
| 5 | Water transition | `reveal_moment.png` | Water arcs up and left and settles at the corners and edges of the frame around the safe text area (x 202-822, y 390-990). | 0.3 - 0.9 s |
| 6 | Final quote presentation | `final.png` | The water frame is complete; the scene dims slightly and the native SwiftUI quote card fades in, centred over the frame, with Dynamic Type and VoiceOver focus. | 1.0 - 1.6 s |

Reduce Motion: `reduced_motion_final.png` — the file jumps straight to the formed frame; the quote fades in (0.2 s).
Tilt (optional, off under Reduce Motion): `tilt_right.png` — the background shifts up to 24 px.

Total from first touch to readable quote: about 2-3 s, inside the brief's 2-4 s.
